//
//  TransactionHistoryView.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import SwiftUI

/// 事务历史视图
struct TransactionHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = CompressionViewModel()
    @State private var selectedTransaction: TransactionLog?
    @State private var selectedOperations: Set<UUID> = []
    @State private var showConfirmRollback = false
    @State private var showConfirmDelete = false
    
    var body: some View {
        VStack(spacing: 0) {
            // 标题栏
            HStack {
                Text("事务历史")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Spacer()
                
                Button("清理过期备份") {
                    Task {
                        await viewModel.cleanupOldBackups()
                    }
                }
                .buttonStyle(.bordered)
                
                Button(action: {
                    dismiss()
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("关闭")
            }
            .padding()
            
            Divider()
            
            // 事务列表
            if viewModel.transactions.isEmpty {
                EmptyTransactionView()
            } else {
                HSplitView {
                    // 左侧：事务列表
                    TransactionListView(
                        transactions: viewModel.transactions,
                        selectedTransaction: $selectedTransaction
                    )
                    .frame(minWidth: 300)
                    
                    // 右侧：事务详情
                    if let transaction = selectedTransaction {
                        TransactionDetailView(
                            transaction: transaction,
                            selectedOperations: $selectedOperations,
                            onRollback: {
                                showConfirmRollback = true
                            },
                            onConfirm: {
                                showConfirmDelete = true
                            }
                        )
                    } else {
                        Text("选择一个事务查看详情")
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
        .frame(minWidth: 800, minHeight: 500)
        .alert("确认回滚", isPresented: $showConfirmRollback) {
            Button("取消", role: .cancel) {}
            Button("回滚", role: .destructive) {
                Task {
                    if let transaction = selectedTransaction {
                        if selectedOperations.isEmpty {
                            await viewModel.rollbackTransaction(transaction)
                        } else {
                            await viewModel.rollbackOperations(
                                in: transaction,
                                operationIDs: Array(selectedOperations)
                            )
                        }
                    }
                }
            }
        } message: {
            if selectedOperations.isEmpty {
                Text("确定要回滚整个事务吗？这将恢复所有文件到压缩前的状态。")
            } else {
                Text("确定要回滚选中的 \(selectedOperations.count) 个操作吗？")
            }
        }
        .alert("确认应用更改", isPresented: $showConfirmDelete) {
            Button("取消", role: .cancel) {}
            Button("确认", role: .destructive) {
                Task {
                    if let transaction = selectedTransaction {
                        await viewModel.confirmChanges(for: transaction)
                        selectedTransaction = nil
                    }
                }
            }
        } message: {
            Text("确认后将永久删除备份文件，无法再回滚。确定要继续吗？")
        }
        .task {
            await viewModel.loadTransactions()
        }
        .onAppear {
            // 清空选择
            selectedTransaction = nil
            selectedOperations.removeAll()
        }
        .onDisappear {
            // 清理状态
            selectedTransaction = nil
            selectedOperations.removeAll()
        }
    }
}

// MARK: - 事务列表

struct TransactionListView: View {
    let transactions: [TransactionLog]
    @Binding var selectedTransaction: TransactionLog?
    
    var body: some View {
        List(transactions, selection: $selectedTransaction) { transaction in
            TransactionRowView(transaction: transaction)
                .tag(transaction)
        }
    }
}

struct TransactionRowView: View {
    let transaction: TransactionLog
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(transaction.timestamp, style: .date)
                    .font(.headline)
                
                Text(transaction.timestamp, style: .time)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            HStack(spacing: 12) {
                Label("\(transaction.entries.count) 文件", systemImage: "doc")
                    .font(.caption)
                
                Label(transaction.formattedTotalSavings, systemImage: "arrow.down.circle")
                    .font(.caption)
                    .foregroundColor(.green)
            }
            
            HStack(spacing: 8) {
                StatusPill(count: transaction.appliedCount, label: "已应用", color: .green)
                StatusPill(count: transaction.revertedCount, label: "已回滚", color: .orange)
                StatusPill(count: transaction.pendingCount, label: "待处理", color: .blue)
            }
        }
        .padding(.vertical, 4)
    }
}

struct StatusPill: View {
    let count: Int
    let label: String
    let color: Color
    
    var body: some View {
        if count > 0 {
            HStack(spacing: 2) {
                Text("\(count)")
                    .font(.caption2)
                    .fontWeight(.bold)
                Text(label)
                    .font(.caption2)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.2))
            .foregroundColor(color)
            .cornerRadius(4)
        }
    }
}

// MARK: - 事务详情

struct TransactionDetailView: View {
    let transaction: TransactionLog
    @Binding var selectedOperations: Set<UUID>
    let onRollback: () -> Void
    let onConfirm: () -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            // 操作栏
            HStack {
                Text("操作详情")
                    .font(.headline)
                
                Spacer()
                
                if transaction.canRevert {
                    Button("回滚选中") {
                        onRollback()
                    }
                    .buttonStyle(.bordered)
                    .disabled(selectedOperations.isEmpty)
                    
                    Button("全部回滚") {
                        selectedOperations.removeAll()
                        onRollback()
                    }
                    .buttonStyle(.borderedProminent)
                }
                
                Button("应用更改") {
                    onConfirm()
                }
                .buttonStyle(.bordered)
                .tint(.green)
            }
            .padding()
            
            Divider()
            
            // 操作列表
            List(transaction.entries, selection: $selectedOperations) { operation in
                OperationRowView(operation: operation)
                    .tag(operation.id)
            }
        }
    }
}

struct OperationRowView: View {
    let operation: FileOperation
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: iconForStatus(operation.rollbackStatus))
                    .foregroundColor(colorForStatus(operation.rollbackStatus))
                
                Text(operation.originalPath.lastPathComponent)
                    .font(.body)
                    .lineLimit(1)
            }
            
            HStack(spacing: 16) {
                Label(
                    AssetItem.formatBytes(operation.originalSize),
                    systemImage: "arrow.right"
                )
                .font(.caption)
                .foregroundColor(.secondary)
                
                Label(
                    AssetItem.formatBytes(operation.compressedSize),
                    systemImage: "checkmark"
                )
                .font(.caption)
                
                Label(
                    operation.formattedSavings,
                    systemImage: "arrow.down.circle"
                )
                .font(.caption)
                .foregroundColor(.green)
                
                Text(String(format: "%.1f%%", operation.compressionRatio))
                    .font(.caption)
                    .foregroundColor(.green)
            }
            
            Text(operation.originalPath.path)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .padding(.vertical, 4)
    }
    
    private func iconForStatus(_ status: RollbackStatus) -> String {
        switch status {
        case .pending: return "clock"
        case .applied: return "checkmark.circle.fill"
        case .reverted: return "arrow.uturn.backward.circle.fill"
        }
    }
    
    private func colorForStatus(_ status: RollbackStatus) -> Color {
        switch status {
        case .pending: return .blue
        case .applied: return .green
        case .reverted: return .orange
        }
    }
}

// MARK: - 空状态

struct EmptyTransactionView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            
            Text("没有事务历史")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("压缩文件后，事务历史将显示在这里")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    TransactionHistoryView()
}

