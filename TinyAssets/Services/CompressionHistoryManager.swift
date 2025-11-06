//
//  CompressionHistoryManager.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation

/// 压缩历史管理器错误
enum CompressionHistoryError: Error, LocalizedError {
    case directoryCreationFailed(String)
    case loadFailed(String)
    case saveFailed(String)
    case invalidProjectPath
    
    var errorDescription: String? {
        switch self {
        case .directoryCreationFailed(let message):
            return "创建目录失败: \(message)"
        case .loadFailed(let message):
            return "加载历史失败: \(message)"
        case .saveFailed(let message):
            return "保存历史失败: \(message)"
        case .invalidProjectPath:
            return "无效的项目路径"
        }
    }
}

/// 压缩历史管理器
/// 负责管理项目级别的压缩历史，实现去重功能
actor CompressionHistoryManager {
    
    // MARK: - 属性
    
    private let fileManager = FileManager.default
    private let historiesDirectory: URL
    
    // 缓存当前加载的历史（按项目路径索引）
    private var loadedHistories: [String: CompressionHistory] = [:]
    
    // MARK: - 初始化
    
    init() throws {
        // 获取应用支持目录
        let appSupport = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        
        let appDirectory = appSupport.appendingPathComponent("TinyAssets", isDirectory: true)
        
        // 设置历史目录路径
        historiesDirectory = appDirectory.appendingPathComponent("compression_histories", isDirectory: true)
        
        // 创建目录
        try createDirectoryIfNeeded()
    }
    
    // MARK: - 公开方法
    
    /// 检查文件是否已压缩
    /// - Parameters:
    ///   - url: 文件 URL
    ///   - projectRoot: 项目根目录
    /// - Returns: 是否已压缩
    func isFileCompressed(at url: URL, projectRoot: URL) async -> Bool {
        do {
            // 加载或获取历史
            let history = try await loadOrCreateHistory(for: projectRoot)
            
            // 计算相对路径
            let relativePath = url.path.replacingOccurrences(
                of: projectRoot.path + "/",
                with: ""
            )
            
            // 检查是否有记录
            guard let record = history.getRecord(for: relativePath) else {
                return false
            }
            
            // 验证文件是否匹配（检查是否被修改）
            let matches = record.matches(fileURL: url, projectRoot: projectRoot)
            
            if !matches {
                // 文件已被修改，移除过期记录
                print("⚠️ 文件已修改，移除过期压缩记录: \(relativePath)")
                await removeCompressedFiles(urls: [url], projectRoot: projectRoot)
                return false
            }
            
            return true
            
        } catch {
            print("❌ 检查压缩历史失败: \(error.localizedDescription)")
            return false
        }
    }
    
    /// 添加压缩成功的文件到历史
    /// - Parameters:
    ///   - url: 文件 URL
    ///   - projectRoot: 项目根目录
    ///   - size: 压缩后的文件大小
    func addCompressedFile(at url: URL, projectRoot: URL, size: Int64) async throws {
        // 获取文件修改时间
        let resourceValues = try url.resourceValues(forKeys: [.contentModificationDateKey])
        let modificationDate = resourceValues.contentModificationDate ?? Date()
        
        // 计算相对路径
        let relativePath = url.path.replacingOccurrences(
            of: projectRoot.path + "/",
            with: ""
        )
        
        // 创建记录
        let record = CompressedAssetRecord(
            relativePath: relativePath,
            fileSize: size,
            modificationDate: modificationDate,
            compressedDate: Date()
        )
        
        // 加载或创建历史
        var history = try await loadOrCreateHistory(for: projectRoot)
        
        // 添加记录
        history.addRecord(record)
        
        // 保存
        try await saveHistory(history)
        
        // 更新缓存
        loadedHistories[projectRoot.path] = history
        
        print("✅ 添加压缩历史记录: \(relativePath)")
    }
    
    /// 移除压缩文件记录（用于回滚）
    /// - Parameters:
    ///   - urls: 文件 URL 列表
    ///   - projectRoot: 项目根目录
    func removeCompressedFiles(urls: [URL], projectRoot: URL) async {
        do {
            var history = try await loadOrCreateHistory(for: projectRoot)
            
            for url in urls {
                let relativePath = url.path.replacingOccurrences(
                    of: projectRoot.path + "/",
                    with: ""
                )
                
                history.removeRecord(relativePath: relativePath)
                print("🗑️ 移除压缩历史记录: \(relativePath)")
            }
            
            // 保存
            try await saveHistory(history)
            
            // 更新缓存
            loadedHistories[projectRoot.path] = history
            
        } catch {
            print("❌ 移除压缩历史失败: \(error.localizedDescription)")
        }
    }
    
    /// 清空指定项目的压缩历史
    /// - Parameter projectRoot: 项目根目录
    func clearProject(at projectRoot: URL) async throws {
        var history = try await loadOrCreateHistory(for: projectRoot)
        
        let recordCount = history.totalRecords
        history.clearAll()
        
        // 保存
        try await saveHistory(history)
        
        // 更新缓存
        loadedHistories[projectRoot.path] = history
        
        print("✅ 已清空项目压缩历史（共 \(recordCount) 条记录）")
    }
    
    /// 获取项目压缩历史统计
    /// - Parameter projectRoot: 项目根目录
    /// - Returns: (总记录数, 最后更新时间)
    func getProjectStats(for projectRoot: URL) async -> (recordCount: Int, lastUpdated: Date?) {
        do {
            let history = try await loadOrCreateHistory(for: projectRoot)
            return (history.totalRecords, history.lastUpdated)
        } catch {
            return (0, nil)
        }
    }
    
    // MARK: - 私有方法
    
    /// 创建目录（如果不存在）
    private func createDirectoryIfNeeded() throws {
        if !fileManager.fileExists(atPath: historiesDirectory.path) {
            do {
                try fileManager.createDirectory(
                    at: historiesDirectory,
                    withIntermediateDirectories: true
                )
                print("✅ 创建压缩历史目录: \(historiesDirectory.path)")
            } catch {
                throw CompressionHistoryError.directoryCreationFailed(error.localizedDescription)
            }
        }
    }
    
    /// 加载或创建历史
    private func loadOrCreateHistory(for projectRoot: URL) async throws -> CompressionHistory {
        let projectPath = projectRoot.path
        
        // 检查缓存
        if let cached = loadedHistories[projectPath] {
            return cached
        }
        
        // 尝试从磁盘加载
        let fileName = CompressionHistory.generateFileName(for: projectPath)
        let fileURL = historiesDirectory.appendingPathComponent(fileName)
        
        if fileManager.fileExists(atPath: fileURL.path) {
            do {
                let history = try CompressionHistory.load(from: fileURL)
                loadedHistories[projectPath] = history
                print("📖 加载压缩历史: \(projectPath) (共 \(history.totalRecords) 条记录)")
                return history
            } catch {
                print("⚠️ 加载历史文件失败，创建新历史: \(error.localizedDescription)")
            }
        }
        
        // 创建新历史
        let newHistory = CompressionHistory(projectPath: projectPath)
        loadedHistories[projectPath] = newHistory
        print("📝 创建新压缩历史: \(projectPath)")
        return newHistory
    }
    
    /// 保存历史
    private func saveHistory(_ history: CompressionHistory) async throws {
        do {
            try history.save(to: historiesDirectory)
        } catch {
            throw CompressionHistoryError.saveFailed(error.localizedDescription)
        }
    }
    
    /// 加载所有历史
    func loadAllHistories() async throws -> [CompressionHistory] {
        let fileURLs = try fileManager.contentsOfDirectory(
            at: historiesDirectory,
            includingPropertiesForKeys: nil
        )
        
        let histories = fileURLs.compactMap { url -> CompressionHistory? in
            try? CompressionHistory.load(from: url)
        }
        
        return histories.sorted { $0.lastUpdated > $1.lastUpdated }
    }
    
    /// 清空所有历史（调试用）
    func clearAllHistories() async throws {
        let histories = try await loadAllHistories()
        
        for history in histories {
            try history.delete(from: historiesDirectory)
        }
        
        loadedHistories.removeAll()
        
        print("✅ 已清空所有压缩历史（共 \(histories.count) 个项目）")
    }
}

