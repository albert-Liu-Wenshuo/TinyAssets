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
    
    // MARK: - 初始化
    
    init() {
        Task {
            do {
                self.transactionManager = try await TransactionManager()
                // 使用 TransactionManager 初始化 CompressionEngine
                self.compressionEngine = await CompressionEngine(transactionManager: transactionManager)
                await loadTransactions()
            } catch {
                print("初始化 TransactionManager 失败: \(error.localizedDescription)")
            }
        }
    }
    
    // MARK: - 压缩功能
    
    /// 开始压缩选中的资产
    /// - Parameter assets: 资产列表
    func startCompression(assets: [AssetItem]) async {
        guard !isCompressing else { return }
        guard let compressionEngine = compressionEngine else {
            print("❌ CompressionEngine 未初始化")
            return
        }
        
        let selectedAssets = assets.filter { $0.isSelected }
        guard !selectedAssets.isEmpty else {
            print("⚠️ 没有选中的资产")
            return
        }
        
        print("🚀 开始压缩 \(selectedAssets.count) 个资产")
        
        isCompressing = true
        compressionProgress = CompressionProgress()
        compressionProgress.totalAssets = selectedAssets.count
        compressionResults.removeAll()
        
        // 开始新事务
        guard let transaction = await transactionManager?.beginTransaction() else {
            print("❌ 无法开始事务")
            isCompressing = false
            return
        }
        
        print("✅ 事务已开始: \(transaction.transactionID)")
        
        do {
            // 执行压缩
            let results = try await compressionEngine.compressAssets(selectedAssets) { assetID, success, message in
                await self.updateCompressionProgress(assetID: assetID, success: success, message: message)
            }
            
            compressionResults = results
            print("✅ 压缩完成：成功 \(results.successful.count) 个，失败 \(results.failed.count) 个")
            
            // 提交事务
            try await transactionManager?.commitTransaction()
            print("✅ 事务已提交")
            
            // 重新加载事务列表
            await loadTransactions()
            
        } catch {
            print("❌ 压缩失败: \(error.localizedDescription)")
            await transactionManager?.abortTransaction()
        }
        
        isCompressing = false
    }
    
    /// 停止压缩
    func stopCompression() async {
        await compressionEngine?.cancelCompression()
        isCompressing = false
    }
    
    /// 更新压缩进度
    private func updateCompressionProgress(assetID: UUID, success: Bool, message: String) {
        compressionProgress.currentAssetID = assetID
        compressionProgress.currentMessage = message
        
        if success {
            compressionProgress.completedCount += 1
        } else {
            compressionProgress.failedCount += 1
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
    /// - Parameter transaction: 要回滚的事务
    func rollbackTransaction(_ transaction: TransactionLog) async {
        do {
            try await transactionManager?.rollbackTransaction(transaction)
            await loadTransactions()
        } catch {
            print("回滚事务失败: \(error.localizedDescription)")
        }
    }
    
    /// 部分回滚（回滚选中的操作）
    /// - Parameters:
    ///   - transaction: 事务
    ///   - operationIDs: 要回滚的操作 ID 列表
    func rollbackOperations(in transaction: TransactionLog, operationIDs: [UUID]) async {
        guard let manager = transactionManager else { return }
        
        for operationID in operationIDs {
            if let operation = transaction.entries.first(where: { $0.id == operationID }) {
                do {
                    try await manager.rollbackOperation(operation)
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
}

