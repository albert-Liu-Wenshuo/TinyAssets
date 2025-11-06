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
    case noEligibleAssets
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
        case .noEligibleAssets:
            return "选中的文件已全部压缩，无需重复执行"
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
    private let historyManager: CompressionHistoryManager?
    
    // MARK: - 状态
    
    private var isCompressing = false
    private var isCancelled = false
    private var currentProjectRoot: URL?
    
    // MARK: - 初始化
    
    init(transactionManager: TransactionManager? = nil,
         historyManager: CompressionHistoryManager? = nil) {
        let processorCount = ProcessInfo.processInfo.activeProcessorCount
        self.maxConcurrentTasks = max(1, processorCount - 1)
        self.transactionManager = transactionManager
        self.historyManager = historyManager
    }
    
    // MARK: - 公开方法
    
    /// 批量压缩资产
    /// - Parameters:
    ///   - assets: 要压缩的资产列表
    ///   - projectRoot: 项目根目录（用于记录压缩历史）
    ///   - progressHandler: 进度回调（资产 ID，是否成功，消息）
    /// - Returns: 压缩结果列表
    func compressAssets(
        _ assets: [AssetItem],
        projectRoot: URL,
        progressHandler: @escaping (UUID, Bool, String) async -> Void
    ) async throws -> [CompressionResult] {
        guard !isCompressing else {
            throw CompressionError.compressionFailed("压缩正在进行中")
        }
        
        isCompressing = true
        isCancelled = false
        currentProjectRoot = projectRoot
        defer {
            isCompressing = false
            currentProjectRoot = nil
        }
        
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
        
        // 注意：不在开始时调用 progressHandler，避免重复计数
        // 只在完成（成功或失败）时调用一次
        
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
            
            // 记录到压缩历史
            if let historyManager = historyManager, let projectRoot = currentProjectRoot {
                do {
                    try await historyManager.addCompressedFile(
                        at: asset.url,
                        projectRoot: projectRoot,
                        size: compressedSize
                    )
                } catch {
                    print("⚠️ 记录压缩历史失败: \(error.localizedDescription)")
                }
            }
            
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
        print("🖼️ [PNG] 开始压缩 PNG 文件: \(asset.fileName)")
        print("   原始大小: \(AssetItem.formatBytes(asset.allocatedSize)) (\(asset.allocatedSize) bytes)")

        // 创建临时输出文件
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("png")

        print("   临时输出文件: \(tempURL.path)")

        // 使用 pngquant 压缩（带质量保护）
        let pngquant = PNGQuantWrapper(
            qualityRange: "65-85",     // 标准质量范围
            skipIfLarger: true,        // 如果压缩后更大则跳过
            minQuality: 85,            // 保守模式最低质量
            maxCompressionRatio: 0.5   // 最多压缩到50%（防止过度压缩）
        )
        let pngquantResult = try await pngquant.compress(input: asset.url, output: tempURL)

        print("   PNGQuant 返回大小: \(AssetItem.formatBytes(pngquantResult)) (\(pngquantResult) bytes)")

        // 获取压缩后文件的实际大小（再次确认）
        let attributes = try FileManager.default.attributesOfItem(atPath: tempURL.path)
        let compressedSize = attributes[.size] as? Int64 ?? 0

        print("   文件系统报告大小: \(AssetItem.formatBytes(compressedSize)) (\(compressedSize) bytes)")

        // 检查压缩效果
        let compressionRatio = asset.allocatedSize > 0 ? Double(compressedSize) / Double(asset.allocatedSize) : 0
        let savingsRatio = asset.allocatedSize > 0 ? Double(asset.allocatedSize - compressedSize) / Double(asset.allocatedSize) : 0

        print("   压缩后占原始大小比例: \(String(format: "%.1f%%", compressionRatio * 100))")
        print("   节省比例: \(String(format: "%.1f%%", savingsRatio * 100))")

        // 警告过度压缩
        if compressionRatio < 0.1 { // 压缩到小于10%
            print("⚠️ [PNG] 警告：过度压缩！压缩率 \(String(format: "%.1f%%", compressionRatio * 100)) 过低")
            print("   原始文件: \(asset.url.path)")
            print("   临时文件: \(tempURL.path)")
        }

        // 使用 TransactionManager 替换文件
        if let transactionManager = transactionManager {
            let operation = try await transactionManager.replaceFile(
                original: asset.url,
                with: tempURL,
                originalSize: asset.allocatedSize,
                compressedSize: compressedSize
            )
            print("✅ [PNG] 文件替换成功，备份位置: \(operation.backupPath.path)")
        } else {
            // 如果没有 TransactionManager，清理临时文件
            try? FileManager.default.removeItem(at: tempURL)
            throw CompressionError.compressionFailed("TransactionManager 未初始化")
        }

        print("✅ [PNG] PNG 压缩完成，最终大小: \(AssetItem.formatBytes(compressedSize))")
        return compressedSize
    }
    
    /// 压缩 JPEG 文件
    private func compressJPEG(_ asset: AssetItem) async throws -> Int64 {
        print("🖼️ [JPEG] 开始压缩 JPEG 文件: \(asset.fileName)")
        print("   原始大小: \(AssetItem.formatBytes(asset.allocatedSize)) (\(asset.allocatedSize) bytes)")

        // 创建临时输出文件
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("jpg")

        print("   临时输出文件: \(tempURL.path)")

        // 使用 mozjpeg 压缩（带质量保护）
        let mozjpeg = MozJPEGWrapper(
            quality: 80,                // 标准质量
            progressive: true,          // 渐进式编码
            maxCompressionRatio: 0.5    // 最多压缩到50%（防止过度压缩）
        )
        let mozjpegResult = try await mozjpeg.compress(input: asset.url, output: tempURL)

        print("   MozJPEG 返回大小: \(AssetItem.formatBytes(mozjpegResult)) (\(mozjpegResult) bytes)")

        // 获取压缩后文件的实际大小（再次确认）
        let attributes = try FileManager.default.attributesOfItem(atPath: tempURL.path)
        let compressedSize = attributes[.size] as? Int64 ?? 0

        print("   文件系统报告大小: \(AssetItem.formatBytes(compressedSize)) (\(compressedSize) bytes)")

        // 检查压缩效果
        let compressionRatio = asset.allocatedSize > 0 ? Double(compressedSize) / Double(asset.allocatedSize) : 0
        let savingsRatio = asset.allocatedSize > 0 ? Double(asset.allocatedSize - compressedSize) / Double(asset.allocatedSize) : 0

        print("   压缩后占原始大小比例: \(String(format: "%.1f%%", compressionRatio * 100))")
        print("   节省比例: \(String(format: "%.1f%%", savingsRatio * 100))")

        // 警告过度压缩
        if compressionRatio < 0.1 { // 压缩到小于10%
            print("⚠️ [JPEG] 警告：过度压缩！压缩率 \(String(format: "%.1f%%", compressionRatio * 100)) 过低")
            print("   原始文件: \(asset.url.path)")
            print("   临时文件: \(tempURL.path)")
        }

        // 使用 TransactionManager 替换文件
        if let transactionManager = transactionManager {
            let operation = try await transactionManager.replaceFile(
                original: asset.url,
                with: tempURL,
                originalSize: asset.allocatedSize,
                compressedSize: compressedSize
            )
            print("✅ [JPEG] 文件替换成功，备份位置: \(operation.backupPath.path)")
        } else {
            // 如果没有 TransactionManager，清理临时文件
            try? FileManager.default.removeItem(at: tempURL)
            throw CompressionError.compressionFailed("TransactionManager 未初始化")
        }

        print("✅ [JPEG] JPEG 压缩完成，最终大小: \(AssetItem.formatBytes(compressedSize))")
        return compressedSize
    }
}

// MARK: - 压缩进度跟踪

/// 压缩进度
struct CompressionProgress: Equatable {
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
    
    static func == (lhs: CompressionProgress, rhs: CompressionProgress) -> Bool {
        return lhs.totalAssets == rhs.totalAssets &&
               lhs.completedCount == rhs.completedCount &&
               lhs.failedCount == rhs.failedCount &&
               lhs.currentAssetID == rhs.currentAssetID &&
               lhs.currentMessage == rhs.currentMessage
    }
}

