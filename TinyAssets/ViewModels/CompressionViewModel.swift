//
//  CompressionViewModel.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation
import SwiftUI

/// 压缩和回滚视图模型
@MainActor
class CompressionViewModel: ObservableObject {
    
    // MARK: - Published 属性
    
    @Published var compressionResults: [CompressionResult] = []
    @Published var transactions: [TransactionLog] = []
    @Published var isCompressing = false
    @Published var compressionProgress: CompressionProgress = CompressionProgress()
    
    // MARK: - 服务
    
    private var compressionEngine: CompressionEngine?
    private var transactionManager: TransactionManager?
    private let historyManager: CompressionHistoryManager?
    
    // MARK: - 初始化
    
    init(historyManager: CompressionHistoryManager? = nil) {
        self.historyManager = historyManager
        
        Task {
            do {
                self.transactionManager = try await TransactionManager(historyManager: historyManager)
                // 使用 TransactionManager 和 HistoryManager 初始化 CompressionEngine
                self.compressionEngine = await CompressionEngine(
                    transactionManager: transactionManager,
                    historyManager: historyManager
                )
                await loadTransactions()
            } catch {
                print("初始化 TransactionManager 失败: \(error.localizedDescription)")
            }
        }
    }
    
    // MARK: - 压缩功能
    
    /// 开始压缩选中的资产
    /// - Parameters:
    ///   - assets: 资产列表
    ///   - projectRoot: 项目根目录（用于记录压缩历史）
    func startCompression(assets: [AssetItem], projectRoot: URL) async throws {
        guard !isCompressing else {
            print("⚠️ 已有压缩任务在进行中")
            throw CompressionError.compressionFailed("已有压缩任务在进行中")
        }
        
        guard let compressionEngine = compressionEngine else {
            print("❌ CompressionEngine 未初始化")
            throw CompressionError.compressionFailed("压缩引擎未初始化")
        }
        
        let selectedAssets = assets.filter { $0.isSelected }
        guard !selectedAssets.isEmpty else {
            print("⚠️ 没有选中的资产")
            throw CompressionError.compressionFailed("没有选中任何资产")
        }
        
        // 过滤已压缩的资产（基于历史记录）
        var assetsToCompress: [AssetItem] = []
        if let historyManager = historyManager {
            for asset in selectedAssets {
                let alreadyCompressed = await historyManager.isFileCompressed(
                    at: asset.url,
                    projectRoot: projectRoot
                )
                if !alreadyCompressed {
                    assetsToCompress.append(asset)
                }
            }
        } else {
            assetsToCompress = selectedAssets
        }

        guard !assetsToCompress.isEmpty else {
            print("⚠️ 所选资产均已压缩，无需重复执行")
            throw CompressionError.noEligibleAssets
        }

        print("🚀 开始压缩 \(assetsToCompress.count) 个资产")
        
        isCompressing = true
        
        // 完全重置进度状态
        compressionProgress = CompressionProgress()
        compressionProgress.totalAssets = assetsToCompress.count
        compressionProgress.completedCount = 0
        compressionProgress.failedCount = 0
        compressionProgress.currentMessage = ""
        compressionProgress.currentAssetID = nil
        
        compressionResults.removeAll()
        
        defer { isCompressing = false }
        
        // 开始新事务
        guard let transaction = await transactionManager?.beginTransaction() else {
            print("❌ 无法开始事务")
            throw CompressionError.compressionFailed("无法创建事务")
        }
        
        print("✅ 事务已开始: \(transaction.transactionID)")
        
        do {
            // 执行压缩
            let results = try await compressionEngine.compressAssets(
                assetsToCompress,
                projectRoot: projectRoot
            ) { assetID, success, message in
                await self.updateCompressionProgress(assetID: assetID, success: success, message: message)
            }
            
            compressionResults = results
            
            // 记录详细结果
            let successful = results.successful
            let failed = results.failed
            
            print("✅ 压缩完成：成功 \(successful.count) 个，失败 \(failed.count) 个")
            
            if !successful.isEmpty {
                print("   节省空间：\(AssetItem.formatBytes(results.totalSavings))")
            }
            
            if !failed.isEmpty {
                print("   失败文件：")
                for result in failed.prefix(5) {
                    print("     - \(result.errorDescription ?? "未知错误")")
                }
                if failed.count > 5 {
                    print("     ... 还有 \(failed.count - 5) 个失败")
                }
            }
            
            // 提交事务
            try await transactionManager?.commitTransaction()
            print("✅ 事务已提交")
            
            // 重新加载事务列表
            await loadTransactions()
            
        } catch {
            print("❌ 压缩过程出错: \(error.localizedDescription)")
            await transactionManager?.abortTransaction()
            print("⚠️ 事务已回滚")
            throw error
        }
    }
    
    /// 停止压缩
    func stopCompression() async {
        await compressionEngine?.cancelCompression()
        isCompressing = false
    }
    
    /// 更新压缩进度
    /// - Note: 此方法在 MainActor 上同步执行，确保线程安全
    /// - Note: 每个资产只会调用一次（完成时），不会在开始时调用
    @MainActor
    private func updateCompressionProgress(assetID: UUID, success: Bool, message: String) {
        // 更新当前处理的资产信息
        compressionProgress.currentAssetID = assetID
        compressionProgress.currentMessage = message
        
        // 更新计数器（每个文件只调用一次，所以直接累加即可）
        if success {
            compressionProgress.completedCount += 1
        } else {
            compressionProgress.failedCount += 1
        }
        
        // 打印调试信息
        let currentTotal = compressionProgress.completedCount + compressionProgress.failedCount
        print("📊 进度更新: 完成=\(compressionProgress.completedCount), 失败=\(compressionProgress.failedCount), 总计=\(currentTotal)/\(compressionProgress.totalAssets), 进度=\(String(format: "%.1f%%", compressionProgress.progress * 100))")
        
        // 验证数据一致性（调试用）
        if currentTotal > compressionProgress.totalAssets {
            print("⚠️ 警告：处理总数(\(currentTotal))超过预期总数(\(compressionProgress.totalAssets))！")
        }
    }
    
    // MARK: - 回滚功能
    
    /// 加载所有事务
    func loadTransactions() async {
        do {
            if let loadedTransactions = try await transactionManager?.loadAllTransactions() {
                transactions = loadedTransactions
            }
        } catch {
            print("加载事务失败: \(error.localizedDescription)")
        }
    }
    
    /// 完全回滚事务
    /// - Parameters:
    ///   - transaction: 要回滚的事务
    ///   - projectRoot: 项目根目录（用于同步压缩历史）
    func rollbackTransaction(_ transaction: TransactionLog, projectRoot: URL? = nil) async {
        do {
            try await transactionManager?.rollbackTransaction(transaction, projectRoot: projectRoot)
            await loadTransactions()
        } catch {
            print("回滚事务失败: \(error.localizedDescription)")
        }
    }
    
    /// 部分回滚（回滚选中的操作）
    /// - Parameters:
    ///   - transaction: 事务
    ///   - operationIDs: 要回滚的操作 ID 列表
    ///   - projectRoot: 项目根目录（用于同步压缩历史）
    func rollbackOperations(in transaction: TransactionLog, operationIDs: [UUID], projectRoot: URL? = nil) async {
        guard let manager = transactionManager else { return }
        
        for operationID in operationIDs {
            if let operation = transaction.entries.first(where: { $0.id == operationID }) {
                do {
                    try await manager.rollbackOperation(operation, projectRoot: projectRoot)
                } catch {
                    print("回滚操作失败: \(error.localizedDescription)")
                }
            }
        }
        
        await loadTransactions()
    }
    
    /// 确认应用更改（删除备份）
    /// - Parameter transaction: 事务
    func confirmChanges(for transaction: TransactionLog) async {
        do {
            try await transactionManager?.confirmChanges(for: transaction)
            await loadTransactions()
        } catch {
            print("确认更改失败: \(error.localizedDescription)")
        }
    }
    
    /// 清理过期备份
    func cleanupOldBackups() async {
        await transactionManager?.cleanupOldBackups(olderThanDays: 7)
        await loadTransactions()
    }
    
    /// 清空所有事务历史（删除所有事务及其备份文件）
    func clearAllTransactions() async {
        do {
            try await transactionManager?.clearAllTransactions()
            await loadTransactions()
            print("✅ 已清空所有事务历史")
        } catch {
            print("❌ 清空事务历史失败: \(error.localizedDescription)")
        }
    }
    
    /// 删除单个事务
    /// - Parameter transaction: 要删除的事务
    func deleteTransaction(_ transaction: TransactionLog) async {
        do {
            try await transactionManager?.deleteTransaction(transaction)
            await loadTransactions()
            print("✅ 已删除事务: \(transaction.transactionID)")
        } catch {
            print("❌ 删除事务失败: \(error.localizedDescription)")
        }
    }
}

