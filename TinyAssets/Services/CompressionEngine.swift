//
//  CompressionEngine.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation

/// 压缩引擎错误
enum CompressionError: Error, LocalizedError {
    case unsupportedFormat
    case compressionFailed(String)
    case toolNotFound
    case invalidOutput
    
    var errorDescription: String? {
        switch self {
        case .unsupportedFormat:
            return "不支持的图像格式"
        case .compressionFailed(let message):
            return "压缩失败: \(message)"
        case .toolNotFound:
            return "未找到压缩工具"
        case .invalidOutput:
            return "压缩输出无效"
        }
    }
}

/// 压缩引擎协调器
/// 使用 TaskGroup 实现并发控制的高性能压缩
actor CompressionEngine {
    
    // MARK: - 配置
    
    /// 最大并发任务数（CPU 核心数 - 1）
    private let maxConcurrentTasks: Int
    
    /// PNG 质量范围
    private let pngQualityRange = "65-85"
    
    /// JPEG 质量
    private let jpegQuality = 80
    
    // MARK: - 依赖
    
    private let transactionManager: TransactionManager?
    
    // MARK: - 状态
    
    private var isCompressing = false
    private var isCancelled = false
    
    // MARK: - 初始化
    
    init(transactionManager: TransactionManager? = nil) {
        let processorCount = ProcessInfo.processInfo.activeProcessorCount
        self.maxConcurrentTasks = max(1, processorCount - 1)
        self.transactionManager = transactionManager
    }
    
    // MARK: - 公开方法
    
    /// 批量压缩资产
    /// - Parameters:
    ///   - assets: 要压缩的资产列表
    ///   - progressHandler: 进度回调（资产 ID，是否成功，消息）
    /// - Returns: 压缩结果列表
    func compressAssets(
        _ assets: [AssetItem],
        progressHandler: @escaping (UUID, Bool, String) async -> Void
    ) async throws -> [CompressionResult] {
        guard !isCompressing else {
            throw CompressionError.compressionFailed("压缩正在进行中")
        }
        
        isCompressing = true
        isCancelled = false
        defer { isCompressing = false }
        
        var results: [CompressionResult] = []
        
        // 使用 TaskGroup 进行并发控制
        await withTaskGroup(of: CompressionResult.self) { group in
            var activeTaskCount = 0
            var assetIterator = assets.makeIterator()
            
            // 启动初始任务
            while activeTaskCount < maxConcurrentTasks, let asset = assetIterator.next() {
                group.addTask {
                    await self.compressSingleAsset(asset, progressHandler: progressHandler)
                }
                activeTaskCount += 1
            }
            
            // 处理完成的任务并启动新任务
            for await result in group {
                results.append(result)
                
                // 检查是否取消
                if await self.isCancelled {
                    break
                }
                
                // 添加下一个任务
                if let nextAsset = assetIterator.next() {
                    group.addTask {
                        await self.compressSingleAsset(nextAsset, progressHandler: progressHandler)
                    }
                }
            }
        }
        
        return results
    }
    
    /// 取消压缩
    func cancelCompression() {
        isCancelled = true
    }
    
    // MARK: - 私有方法
    
    /// 压缩单个资产
    private func compressSingleAsset(
        _ asset: AssetItem,
        progressHandler: @escaping (UUID, Bool, String) async -> Void
    ) async -> CompressionResult {
        let startTime = Date()
        
        // 报告开始
        await progressHandler(asset.id, false, "开始压缩...")
        
        do {
            // 根据文件类型选择压缩方法
            let compressedSize: Int64
            
            if asset.isPNG {
                compressedSize = try await compressPNG(asset)
            } else if asset.isJPEG {
                compressedSize = try await compressJPEG(asset)
            } else {
                throw CompressionError.unsupportedFormat
            }
            
            let duration = Date().timeIntervalSince(startTime)
            
            // 报告成功
            let savedBytes = asset.allocatedSize - compressedSize
            let savedMB = Double(savedBytes) / (1024 * 1024)
            await progressHandler(asset.id, true, String(format: "节省 %.2f MB", savedMB))
            
            return CompressionResult.success(
                assetID: asset.id,
                originalSize: asset.allocatedSize,
                compressedSize: compressedSize,
                duration: duration
            )
            
        } catch {
            let duration = Date().timeIntervalSince(startTime)
            
            // 报告失败
            await progressHandler(asset.id, false, "压缩失败: \(error.localizedDescription)")
            
            return CompressionResult.failure(
                assetID: asset.id,
                originalSize: asset.allocatedSize,
                error: error,
                duration: duration
            )
        }
    }
    
    /// 压缩 PNG 文件
    private func compressPNG(_ asset: AssetItem) async throws -> Int64 {
        // 创建临时输出文件
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("png")
        
        // 使用 pngquant 压缩
        let pngquant = PNGQuantWrapper()
        _ = try await pngquant.compress(input: asset.url, output: tempURL)
        
        // 获取压缩后文件的实际大小
        let attributes = try FileManager.default.attributesOfItem(atPath: tempURL.path)
        let compressedSize = attributes[.size] as? Int64 ?? 0
        
        // 使用 TransactionManager 替换文件
        if let transactionManager = transactionManager {
            _ = try await transactionManager.replaceFile(
                original: asset.url,
                with: tempURL,
                originalSize: asset.allocatedSize,
                compressedSize: compressedSize
            )
        } else {
            // 如果没有 TransactionManager，清理临时文件
            try? FileManager.default.removeItem(at: tempURL)
            throw CompressionError.compressionFailed("TransactionManager 未初始化")
        }
        
        return compressedSize
    }
    
    /// 压缩 JPEG 文件
    private func compressJPEG(_ asset: AssetItem) async throws -> Int64 {
        // 创建临时输出文件
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("jpg")
        
        // 使用 mozjpeg 压缩
        let mozjpeg = MozJPEGWrapper()
        _ = try await mozjpeg.compress(input: asset.url, output: tempURL)
        
        // 获取压缩后文件的实际大小
        let attributes = try FileManager.default.attributesOfItem(atPath: tempURL.path)
        let compressedSize = attributes[.size] as? Int64 ?? 0
        
        // 使用 TransactionManager 替换文件
        if let transactionManager = transactionManager {
            _ = try await transactionManager.replaceFile(
                original: asset.url,
                with: tempURL,
                originalSize: asset.allocatedSize,
                compressedSize: compressedSize
            )
        } else {
            // 如果没有 TransactionManager，清理临时文件
            try? FileManager.default.removeItem(at: tempURL)
            throw CompressionError.compressionFailed("TransactionManager 未初始化")
        }
        
        return compressedSize
    }
}

// MARK: - 压缩进度跟踪

/// 压缩进度
struct CompressionProgress {
    var totalAssets: Int = 0
    var completedCount: Int = 0
    var failedCount: Int = 0
    var currentAssetID: UUID?
    var currentMessage: String = ""
    
    var progress: Double {
        guard totalAssets > 0 else { return 0 }
        return Double(completedCount + failedCount) / Double(totalAssets)
    }
    
    var isComplete: Bool {
        return (completedCount + failedCount) >= totalAssets
    }
}

