//
//  TransactionManager.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation

/// 事务管理器错误
enum TransactionError: Error, LocalizedError {
    case backupFailed(String)
    case replacementFailed(String)
    case rollbackFailed(String)
    case logSaveFailed(String)
    case invalidTransaction
    
    var errorDescription: String? {
        switch self {
        case .backupFailed(let message):
            return "备份失败: \(message)"
        case .replacementFailed(let message):
            return "文件替换失败: \(message)"
        case .rollbackFailed(let message):
            return "回滚失败: \(message)"
        case .logSaveFailed(let message):
            return "事务日志保存失败: \(message)"
        case .invalidTransaction:
            return "无效的事务"
        }
    }
}

/// 事务管理器
/// 负责原子性文件操作和事务日志管理
actor TransactionManager {
    
    // MARK: - 属性
    
    private let fileManager = FileManager.default
    private var currentTransaction: TransactionLog?
    
    // 目录路径
    private let transactionsDirectory: URL
    private let backupsDirectory: URL
    
    // 依赖
    private let historyManager: CompressionHistoryManager?
    
    // MARK: - 初始化
    
    init(historyManager: CompressionHistoryManager? = nil) throws {
        self.historyManager = historyManager
        // 获取应用支持目录
        let appSupport = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        
        let appDirectory = appSupport.appendingPathComponent("TinyAssets", isDirectory: true)
        
        // 设置目录路径
        transactionsDirectory = appDirectory.appendingPathComponent("transactions", isDirectory: true)
        backupsDirectory = appDirectory.appendingPathComponent("backups", isDirectory: true)
        
        // 创建目录
        try createDirectoriesIfNeeded()
        
        // 清理过期备份
        Task {
            await self.cleanupOldBackups(olderThanDays: 7)
        }
    }
    
    // MARK: - 事务管理
    
    /// 开始新事务
    func beginTransaction() -> TransactionLog {
        let transaction = TransactionLog()
        currentTransaction = transaction
        return transaction
    }
    
    /// 获取当前事务
    func getCurrentTransaction() -> TransactionLog? {
        return currentTransaction
    }
    
    /// 提交事务（保存日志）
    func commitTransaction() async throws {
        guard let transaction = currentTransaction else {
            throw TransactionError.invalidTransaction
        }
        
        do {
            try transaction.save(to: transactionsDirectory)
            currentTransaction = nil
        } catch {
            throw TransactionError.logSaveFailed(error.localizedDescription)
        }
    }
    
    /// 放弃当前事务
    func abortTransaction() {
        currentTransaction = nil
    }
    
    // MARK: - 原子性文件操作
    
    /// 原子性替换文件（带备份）
    /// - Parameters:
    ///   - originalURL: 原始文件 URL
    ///   - compressedURL: 压缩后文件 URL
    ///   - originalSize: 原始文件大小
    ///   - compressedSize: 压缩后文件大小
    /// - Returns: 文件操作记录
    func replaceFile(
        original originalURL: URL,
        with compressedURL: URL,
        originalSize: Int64,
        compressedSize: Int64
    ) async throws -> FileOperation {
        
        // 1. 创建备份文件路径
        let backupURL = generateBackupURL(for: originalURL)
        
        // 2. 原子性备份原始文件
        do {
            try fileManager.copyItem(at: originalURL, to: backupURL)
        } catch {
            throw TransactionError.backupFailed(error.localizedDescription)
        }
        
        // 3. 原子性替换文件
        do {
            // 使用 replaceItemAt 进行原子替换
            _ = try fileManager.replaceItemAt(
                originalURL,
                withItemAt: compressedURL,
                backupItemName: nil,
                options: .usingNewMetadataOnly
            )
        } catch {
            // 替换失败，尝试恢复备份
            try? fileManager.removeItem(at: backupURL)
            throw TransactionError.replacementFailed(error.localizedDescription)
        }
        
        // 4. 创建操作记录
        let operation = FileOperation(
            originalPath: originalURL,
            backupPath: backupURL,
            originalSize: originalSize,
            compressedSize: compressedSize,
            rollbackStatus: .applied
        )
        
        // 5. 添加到当前事务
        currentTransaction?.addOperation(operation)
        
        return operation
    }
    
    // MARK: - 回滚操作
    
    /// 回滚单个文件操作
    /// - Parameters:
    ///   - operation: 文件操作记录
    ///   - projectRoot: 项目根目录（用于同步压缩历史）
    func rollbackOperation(_ operation: FileOperation, projectRoot: URL? = nil) async throws {
        guard operation.rollbackStatus == .applied else {
            return
        }
        
        // 检查备份文件是否存在
        guard fileManager.fileExists(atPath: operation.backupPath.path) else {
            throw TransactionError.rollbackFailed("备份文件不存在")
        }
        
        do {
            // 删除当前文件
            if fileManager.fileExists(atPath: operation.originalPath.path) {
                try fileManager.removeItem(at: operation.originalPath)
            }
            
            // 恢复备份文件
            try fileManager.copyItem(at: operation.backupPath, to: operation.originalPath)
            
            // 从压缩历史中移除记录
            if let historyManager = historyManager, let projectRoot = projectRoot {
                await historyManager.removeCompressedFiles(
                    urls: [operation.originalPath],
                    projectRoot: projectRoot
                )
            }
            
        } catch {
            throw TransactionError.rollbackFailed(error.localizedDescription)
        }
    }
    
    /// 回滚整个事务
    /// - Parameters:
    ///   - transaction: 事务日志
    ///   - projectRoot: 项目根目录（用于同步压缩历史）
    func rollbackTransaction(_ transaction: TransactionLog, projectRoot: URL? = nil) async throws {
        var failedOperations: [UUID] = []
        
        for operation in transaction.entries where operation.rollbackStatus == .applied {
            do {
                try await rollbackOperation(operation, projectRoot: projectRoot)
            } catch {
                failedOperations.append(operation.id)
                print("回滚操作失败: \(operation.originalPath.path) - \(error.localizedDescription)")
            }
        }
        
        if !failedOperations.isEmpty {
            throw TransactionError.rollbackFailed("部分操作回滚失败")
        }
        
        // 更新事务状态
        var updatedTransaction = transaction
        updatedTransaction.markAllAsReverted()
        try updatedTransaction.save(to: transactionsDirectory)
    }
    
    // MARK: - 备份管理
    
    /// 确认应用更改（删除备份）
    /// - Parameter transaction: 事务日志
    func confirmChanges(for transaction: TransactionLog) async throws {
        // 删除所有备份文件
        for operation in transaction.entries {
            if fileManager.fileExists(atPath: operation.backupPath.path) {
                try? fileManager.removeItem(at: operation.backupPath)
            }
        }
        
        // 删除事务日志
        try transaction.delete(from: transactionsDirectory)
    }
    
    /// 清理过期备份
    /// - Parameter days: 保留天数
    func cleanupOldBackups(olderThanDays days: Int) async {
        let calendar = Calendar.current
        let cutoffDate = calendar.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        
        // 清理事务日志
        do {
            let transactions = try loadAllTransactions()
            
            for transaction in transactions {
                if transaction.timestamp < cutoffDate {
                    // 删除备份文件
                    for operation in transaction.entries {
                        if fileManager.fileExists(atPath: operation.backupPath.path) {
                            try? fileManager.removeItem(at: operation.backupPath)
                        }
                    }
                    
                    // 删除事务日志
                    try? transaction.delete(from: transactionsDirectory)
                }
            }
        } catch {
            print("清理过期备份失败: \(error.localizedDescription)")
        }
    }
    
    /// 清空所有事务历史（删除所有事务及其备份文件）
    func clearAllTransactions() async throws {
        do {
            let transactions = try loadAllTransactions()
            
            for transaction in transactions {
                // 删除备份文件
                for operation in transaction.entries {
                    if fileManager.fileExists(atPath: operation.backupPath.path) {
                        try? fileManager.removeItem(at: operation.backupPath)
                    }
                }
                
                // 删除事务日志
                try? transaction.delete(from: transactionsDirectory)
            }
            
            print("✅ 已清空所有事务历史（共 \(transactions.count) 个事务）")
        } catch {
            print("❌ 清空事务历史失败: \(error.localizedDescription)")
            throw error
        }
    }
    
    /// 删除单个事务及其备份文件
    /// - Parameter transaction: 要删除的事务
    func deleteTransaction(_ transaction: TransactionLog) async throws {
        // 删除备份文件
        for operation in transaction.entries {
            if fileManager.fileExists(atPath: operation.backupPath.path) {
                try? fileManager.removeItem(at: operation.backupPath)
            }
        }
        
        // 删除事务日志
        try transaction.delete(from: transactionsDirectory)
        print("✅ 已删除事务及其备份文件")
    }
    
    // MARK: - 查询方法
    
    /// 加载所有事务日志
    func loadAllTransactions() throws -> [TransactionLog] {
        let fileURLs = try fileManager.contentsOfDirectory(
            at: transactionsDirectory,
            includingPropertiesForKeys: nil
        )
        
        let transactions = fileURLs.compactMap { url -> TransactionLog? in
            try? TransactionLog.load(from: url)
        }
        
        return transactions.sorted { $0.timestamp > $1.timestamp }
    }
    
    /// 加载最新事务
    func loadLatestTransaction() throws -> TransactionLog? {
        let transactions = try loadAllTransactions()
        return transactions.first
    }
    
    // MARK: - 私有方法
    
    /// 创建必要的目录
    private func createDirectoriesIfNeeded() throws {
        try fileManager.createDirectory(
            at: transactionsDirectory,
            withIntermediateDirectories: true
        )
        
        try fileManager.createDirectory(
            at: backupsDirectory,
            withIntermediateDirectories: true
        )
    }
    
    /// 生成备份文件 URL
    private func generateBackupURL(for originalURL: URL) -> URL {
        let fileName = originalURL.lastPathComponent
        let fileExtension = originalURL.pathExtension
        let baseName = fileName.replacingOccurrences(of: ".\(fileExtension)", with: "")
        let uniqueID = UUID().uuidString
        let backupFileName = "\(baseName)_\(uniqueID)_backup.\(fileExtension)"
        
        return backupsDirectory.appendingPathComponent(backupFileName)
    }
}

