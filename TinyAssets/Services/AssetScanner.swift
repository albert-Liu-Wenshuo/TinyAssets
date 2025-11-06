//
//  AssetScanner.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation

/// 资产扫描器错误
enum AssetScannerError: Error, LocalizedError {
    case invalidDirectory
    case accessDenied
    case scanCancelled
    
    var errorDescription: String? {
        switch self {
        case .invalidDirectory:
            return "无效的目录路径"
        case .accessDenied:
            return "没有访问权限"
        case .scanCancelled:
            return "扫描已取消"
        }
    }
}

/// 高性能资产扫描器
/// 使用 AsyncStream 和 URLResourceKey 实现非阻塞式异步扫描
actor AssetScanner {
    
    // MARK: - 配置
    
    /// 排除的目录列表（停用词过滤）
    private let excludedDirectories: Set<String> = [
        ".git",
        "Pods",
        "DerivedData",
        "build",
        ".build",
        "xcuserdata",
        "node_modules",
        ".DS_Store",
        "Carthage",
        ".swiftpm"
    ]
    
    /// 支持的图像扩展名
    private let imageExtensions: Set<String> = [
        "png",
        "jpg",
        "jpeg",
        "heic"
    ]
    
    /// 最小文件大小（字节），小于此大小的文件将被忽略
    private let minimumFileSize: Int64 = 1024 // 1 KB
    
    // MARK: - 依赖
    
    /// 压缩历史管理器（可选）
    private let historyManager: CompressionHistoryManager?
    
    // MARK: - 状态
    
    private var isCancelled = false
    private var skippedCount = 0
    
    // MARK: - 初始化
    
    init(historyManager: CompressionHistoryManager? = nil) {
        self.historyManager = historyManager
    }
    
    // MARK: - 公开方法
    
    /// 扫描目录，返回 AsyncStream 流式产生资产
    /// - Parameters:
    ///   - rootURL: 根目录 URL
    ///   - skipCompressed: 是否跳过已压缩的文件（默认 true）
    /// - Returns: 异步流，逐个产生 AssetItem
    func scanDirectory(_ rootURL: URL, skipCompressed: Bool = true) -> AsyncStream<AssetItem> {
        return AsyncStream { continuation in
            Task {
                do {
                    // 重置取消状态和统计
                    await self.resetCancellation()
                    await self.resetSkippedCount()
                    
                    // 验证目录
                    guard await self.isValidDirectory(rootURL) else {
                        continuation.finish()
                        return
                    }
                    
                    // 开始递归扫描
                    await self.recursiveScan(
                        url: rootURL,
                        projectRoot: rootURL,
                        skipCompressed: skipCompressed,
                        continuation: continuation
                    )
                    
                    // 完成流
                    continuation.finish()
                } catch {
                    print("扫描错误: \(error.localizedDescription)")
                    continuation.finish()
                }
            }
        }
    }
    
    /// 获取上次扫描跳过的文件数量
    func getSkippedCount() -> Int {
        return skippedCount
    }
    
    /// 取消当前扫描
    func cancelScan() {
        isCancelled = true
    }
    
    // MARK: - 私有方法
    
    /// 重置取消状态
    private func resetCancellation() {
        isCancelled = false
    }
    
    /// 重置跳过计数
    private func resetSkippedCount() {
        skippedCount = 0
    }
    
    /// 验证目录是否有效
    private func isValidDirectory(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
        return exists && isDirectory.boolValue
    }
    
    /// 递归扫描目录
    private func recursiveScan(
        url: URL,
        projectRoot: URL,
        skipCompressed: Bool,
        continuation: AsyncStream<AssetItem>.Continuation
    ) async {
        // 检查是否已取消
        if isCancelled {
            return
        }
        
        // 获取目录内容
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: [
                .isDirectoryKey,
                .nameKey,
                .fileSizeKey,
                .totalFileAllocatedSizeKey
            ],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }
        
        // 遍历目录内容
        for case let fileURL as URL in enumerator {
            // 检查是否已取消
            if isCancelled {
                break
            }
            
            do {
                // 获取资源值
                let resourceValues = try fileURL.resourceValues(forKeys: [
                    .isDirectoryKey,
                    .nameKey,
                    .fileSizeKey,
                    .totalFileAllocatedSizeKey
                ])
                
                // 检查是否为目录
                if let isDirectory = resourceValues.isDirectory, isDirectory {
                    // 检查是否应该跳过此目录
                    let dirName = fileURL.lastPathComponent
                    if excludedDirectories.contains(dirName) {
                        enumerator.skipDescendants()
                    }
                    continue
                }
                
                // 检查文件扩展名
                let fileExtension = fileURL.pathExtension.lowercased()
                guard imageExtensions.contains(fileExtension) else {
                    continue
                }
                
                // 获取文件大小
                guard let logicalSize = resourceValues.fileSize,
                      let allocatedSize = resourceValues.totalFileAllocatedSize else {
                    continue
                }
                
                // 过滤太小的文件
                guard Int64(allocatedSize) >= minimumFileSize else {
                    continue
                }
                
                // 检查是否已压缩（如果启用去重）
                if skipCompressed, let historyManager = historyManager {
                    let isCompressed = await historyManager.isFileCompressed(
                        at: fileURL,
                        projectRoot: projectRoot
                    )
                    if isCompressed {
                        skippedCount += 1
                        continue
                    }
                }
                
                // 创建 AssetItem
                let asset = AssetItem(
                    url: fileURL,
                    logicalSize: Int64(logicalSize),
                    allocatedSize: Int64(allocatedSize)
                )
                
                // 产生结果
                continuation.yield(asset)
                
                // 让出控制权，避免阻塞
                await Task.yield()
                
            } catch {
                // 忽略无法访问的文件
                continue
            }
        }
    }
}

// MARK: - 扩展：统计信息

extension AssetScanner {
    
    /// 快速统计目录信息（不创建 AssetItem）
    /// - Parameter rootURL: 根目录 URL
    /// - Returns: (文件数量, 总大小)
    func quickStats(for rootURL: URL) async -> (count: Int, totalSize: Int64) {
        var count = 0
        var totalSize: Int64 = 0
        
        guard isValidDirectory(rootURL) else {
            return (0, 0)
        }
        
        guard let enumerator = FileManager.default.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [
                .isDirectoryKey,
                .totalFileAllocatedSizeKey
            ],
            options: [.skipsHiddenFiles]
        ) else {
            return (0, 0)
        }
        
        for case let fileURL as URL in enumerator {
            do {
                let resourceValues = try fileURL.resourceValues(forKeys: [
                    .isDirectoryKey,
                    .totalFileAllocatedSizeKey
                ])
                
                if let isDirectory = resourceValues.isDirectory, isDirectory {
                    let dirName = fileURL.lastPathComponent
                    if excludedDirectories.contains(dirName) {
                        enumerator.skipDescendants()
                    }
                    continue
                }
                
                let fileExtension = fileURL.pathExtension.lowercased()
                guard imageExtensions.contains(fileExtension) else {
                    continue
                }
                
                if let allocatedSize = resourceValues.totalFileAllocatedSize {
                    count += 1
                    totalSize += Int64(allocatedSize)
                }
            } catch {
                continue
            }
        }
        
        return (count, totalSize)
    }
}

