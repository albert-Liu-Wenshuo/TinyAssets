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
    @StateObject private var viewModel: CompressionViewModel
    @State private var selectedTransaction: TransactionLog?
    @State private var selectedOperations: Set<UUID> = []
    @State private var showConfirmRollback = false
    @State private var showConfirmDelete = false
    @State private var showConfirmClearAll = false
    private let projectRoot: URL?

    init(historyManager: CompressionHistoryManager? = nil, projectRoot: URL? = nil) {
        _viewModel = StateObject(wrappedValue: CompressionViewModel(historyManager: historyManager))
        self.projectRoot = projectRoot
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // 标题栏
            HStack {
                Text("事务历史")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Spacer()
                
                Button("清空所有历史") {
                    showConfirmClearAll = true
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.transactions.isEmpty)
                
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
                        selectedTransaction: $selectedTransaction,
                        onDelete: { transaction in
                            Task {
                                await viewModel.deleteTransaction(transaction)
                                if selectedTransaction?.id == transaction.id {
                                    selectedTransaction = nil
                                }
                            }
                        }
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
                            await viewModel.rollbackTransaction(transaction, projectRoot: projectRoot)
                        } else {
                            await viewModel.rollbackOperations(
                                in: transaction,
                                operationIDs: Array(selectedOperations),
                                projectRoot: projectRoot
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
        .alert("确认清空所有历史", isPresented: $showConfirmClearAll) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) {
                Task {
                    await viewModel.clearAllTransactions()
                    selectedTransaction = nil
                    selectedOperations.removeAll()
                }
            }
        } message: {
            Text("这将删除所有事务历史和备份文件，无法恢复。确定要继续吗？")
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
    var onDelete: ((TransactionLog) -> Void)?
    
    var body: some View {
        List(transactions, selection: $selectedTransaction) { transaction in
            TransactionRowView(transaction: transaction, onDelete: {
                onDelete?(transaction)
            })
            .tag(transaction)
        }
    }
}

struct TransactionRowView: View {
    let transaction: TransactionLog
    var onDelete: (() -> Void)?
    @State private var showDeleteConfirm = false
    
    var body: some View {
        HStack(spacing: 8) {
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
            
            Spacer()
            
            // 删除按钮
            Button(action: {
                showDeleteConfirm = true
            }) {
                Image(systemName: "trash")
                    .foregroundColor(.red)
                    .font(.system(size: 14))
            }
            .buttonStyle(.plain)
            .help("删除此事务")
            .alert("确认删除", isPresented: $showDeleteConfirm) {
                Button("取消", role: .cancel) {}
                Button("删除", role: .destructive) {
                    onDelete?()
                }
            } message: {
                Text("确定要删除此事务及其备份文件吗？此操作无法恢复。")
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
    @State private var showComparison = false
    @State private var selectedOperation: FileOperation?
    @State private var scrollProxy: ScrollViewProxy?

    // 计算属性
    private var allOperationsSelected: Bool {
        selectedOperations.count == transaction.entries.count && !transaction.entries.isEmpty
    }

    private var someOperationsSelected: Bool {
        !selectedOperations.isEmpty && selectedOperations.count < transaction.entries.count
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // 操作栏
            VStack(spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    Text("操作详情")
                        .font(.headline)

                    Spacer()

                    // 按钮组 - 动态布局
                    ViewThatFits(in: .horizontal) {
                        // 优先尝试完整文字布局
                        HStack(spacing: 8) {
                            // 全选按钮
                            Button(action: {
                                if allOperationsSelected {
                                    selectedOperations.removeAll()
                                } else {
                                    selectedOperations = Set(transaction.entries.map { $0.id })
                                }
                            }) {
                                Label(
                                    allOperationsSelected ? "取消全选" : "全选",
                                    systemImage: allOperationsSelected ? "checkmark.circle.fill" : "checkmark.circle"
                                )
                            }
                            .buttonStyle(.bordered)
                            .disabled(transaction.entries.isEmpty)
                            .fixedSize(horizontal: true, vertical: false)

                            if transaction.canRevert {
                                Button(action: onRollback) {
                                    Label("回滚选中", systemImage: "arrow.uturn.backward")
                                }
                                .buttonStyle(.bordered)
                                .disabled(selectedOperations.isEmpty)
                                .fixedSize(horizontal: true, vertical: false)
                            }

                            Button(action: {
                                selectedOperations.removeAll()
                                onRollback()
                            }) {
                                Label("全部回滚", systemImage: "arrow.uturn.backward.circle")
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(!transaction.canRevert)
                            .fixedSize(horizontal: true, vertical: false)

                            Button(action: onConfirm) {
                                Label("应用更改", systemImage: "checkmark.circle")
                            }
                            .buttonStyle(.bordered)
                            .tint(.green)
                            .fixedSize(horizontal: true, vertical: false)
                        }

                        // 如果空间不够，使用短文字布局
                        HStack(spacing: 6) {
                            // 全选按钮（短版）
                            Button(allOperationsSelected ? "全不选" : "全选") {
                                if allOperationsSelected {
                                    selectedOperations.removeAll()
                                } else {
                                    selectedOperations = Set(transaction.entries.map { $0.id })
                                }
                            }
                            .buttonStyle(.bordered)
                            .disabled(transaction.entries.isEmpty)
                            .lineLimit(1)

                            if transaction.canRevert {
                                Button("回滚选中", action: onRollback)
                                    .buttonStyle(.bordered)
                                    .disabled(selectedOperations.isEmpty)
                                    .lineLimit(1)
                            }

                            Button("全部回滚") {
                                selectedOperations.removeAll()
                                onRollback()
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(!transaction.canRevert)
                            .lineLimit(1)

                            Button("应用", action: onConfirm)
                                .buttonStyle(.bordered)
                                .tint(.green)
                                .lineLimit(1)
                        }

                        // 最后使用图标布局
                        HStack(spacing: 6) {
                            if transaction.canRevert {
                                Button(action: onRollback) {
                                    Image(systemName: "arrow.uturn.backward")
                                }
                                .buttonStyle(.bordered)
                                .disabled(selectedOperations.isEmpty)
                                .help("回滚选中")
                            }

                            Button(action: {
                                selectedOperations.removeAll()
                                onRollback()
                            }) {
                                Image(systemName: "arrow.uturn.backward.circle")
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(!transaction.canRevert)
                            .help("全部回滚")

                            Button(action: onConfirm) {
                                Image(systemName: "checkmark.circle")
                            }
                            .buttonStyle(.bordered)
                            .tint(.green)
                            .help("应用更改")
                        }
                    }
                }

                // 统计信息
                HStack(spacing: 20) {
                    HStack(spacing: 4) {
                        Image(systemName: "doc")
                            .foregroundColor(.secondary)
                        Text("\(transaction.entries.count) 个文件")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down.circle")
                            .foregroundColor(.green)
                        Text(transaction.formattedTotalSavings)
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.green)
                    }

                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        Text("\(selectedOperations.count) 个已选择")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    // 滚动到顶部按钮
                    if transaction.entries.count > 5 {
                        Button(action: {
                            if let firstOperationID = transaction.entries.first?.id {
                                withAnimation(.easeOut(duration: 0.3)) {
                                    scrollProxy?.scrollTo(firstOperationID, anchor: .top)
                                }
                            }
                        }) {
                            Image(systemName: "chevron.up")
                                .font(.system(size: 14))
                                .foregroundColor(.accentColor)
                        }
                        .buttonStyle(.plain)
                        .help("滚动到顶部")
                        .fixedSize()
                    }
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 8)
                .background(Color.secondary.opacity(0.05))
                .cornerRadius(6)
            }
            .padding()

            Divider()

            // 操作列表
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(transaction.entries) { operation in
                            OperationRowView(
                                operation: operation,
                                isSelected: selectedOperations.contains(operation.id),
                                onToggleSelection: {
                                    if selectedOperations.contains(operation.id) {
                                        selectedOperations.remove(operation.id)
                                    } else {
                                        selectedOperations.insert(operation.id)
                                    }
                                },
                                onShowComparison: {
                                    selectedOperation = operation
                                    showComparison = true
                                }
                            )
                            .padding(.horizontal, 8)
                            .id(operation.id) // 为每个操作添加唯一ID用于滚动
                        }
                    }
                    .padding(.vertical, 8)
                }
                .onAppear {
                    self.scrollProxy = proxy
                }
            }
        }
        .sheet(isPresented: $showComparison) {
            if let operation = selectedOperation {
                CompressionComparisonSheet(operation: operation)
            }
        }
    }
}

struct OperationRowView: View {
    let operation: FileOperation
    let isSelected: Bool
    let onToggleSelection: () -> Void
    let onShowComparison: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 文件名和状态
            HStack(spacing: 8) {
                // 选择复选框
                Button(action: onToggleSelection) {
                    Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                        .foregroundColor(isSelected ? .accentColor : .secondary)
                        .font(.system(size: 16))
                }
                .buttonStyle(.plain)
                
                Image(systemName: iconForStatus(operation.rollbackStatus))
                    .foregroundColor(colorForStatus(operation.rollbackStatus))
                    .font(.system(size: 14))

                Text(operation.originalPath.lastPathComponent)
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(2)
                    .truncationMode(.middle)

                Spacer()

                // 压缩率标签
                Text(String(format: "%.1f%%", operation.compressionRatio))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.green)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.green.opacity(0.1))
                    .cornerRadius(4)
                
                // 预览按钮
                Button(action: onShowComparison) {
                    Image(systemName: "eye.fill")
                        .foregroundColor(.accentColor)
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)
                .help("查看压缩前后对比")
            }

            // 文件大小信息
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 16) {
                    // 原始大小
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                        Text(AssetItem.formatBytes(operation.originalSize))
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }

                    // 压缩后大小
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12))
                            .foregroundColor(.green)
                        Text(AssetItem.formatBytes(operation.compressedSize))
                            .font(.system(size: 12))
                            .foregroundColor(.primary)
                    }

                    // 节省空间
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down.circle")
                            .font(.system(size: 12))
                            .foregroundColor(.green)
                        Text(operation.formattedSavings)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.green)
                    }
                }
            }

            // 文件路径（可滚动查看完整路径）
            VStack(alignment: .leading, spacing: 4) {
                Text("路径")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.secondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    Text(operation.originalPath.path)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.secondary)
                        .padding(.vertical, 2)
                }
                .frame(height: 20)
                .background(Color.secondary.opacity(0.05))
                .cornerRadius(4)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isSelected ? Color.accentColor.opacity(0.1) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.accentColor.opacity(0.5) : Color.clear, lineWidth: 2)
        )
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

// MARK: - 压缩对比预览窗口

struct CompressionComparisonSheet: View {
    let operation: FileOperation
    @Environment(\.dismiss) private var dismiss
    @State private var originalImage: NSImage?
    @State private var compressedImage: NSImage?
    @State private var isLoading = true
    
    var body: some View {
        VStack(spacing: 0) {
            // 标题栏
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("压缩前后对比")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text(operation.originalPath.lastPathComponent)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                
                Spacer()
                
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("关闭")
            }
            .padding()
            
            Divider()
            
            // 主要内容区域 - 默认使用水平对比布局
            ScrollView {
                HStack(spacing: 24) {
                    imageComparisonSection(isVertical: false)
                }
                .padding()
            }
            
            Divider()
            
            // 底部信息栏
            HStack(spacing: 24) {
                InfoItem(
                    label: "压缩前",
                    value: AssetItem.formatBytes(operation.originalSize),
                    color: .secondary
                )
                
                Image(systemName: "arrow.right")
                    .foregroundColor(.secondary)
                
                InfoItem(
                    label: "压缩后",
                    value: AssetItem.formatBytes(operation.compressedSize),
                    color: .blue
                )
                
                Divider()
                    .frame(height: 30)
                
                InfoItem(
                    label: "节省空间",
                    value: operation.formattedSavings,
                    color: .green
                )
                
                InfoItem(
                    label: "压缩率",
                    value: String(format: "%.1f%%", operation.compressionRatio),
                    color: .green
                )
                
                Spacer()
            }
            .padding()
        }
        .frame(minWidth: 1400, idealWidth: 1600, minHeight: 900, idealHeight: 1000)
        .task {
            await loadImages()
        }
    }
    
    @ViewBuilder
    private func imageComparisonSection(isVertical: Bool) -> some View {
        if isVertical {
            // 垂直布局
            VStack(spacing: 16) {
                imageCard(
                    title: "压缩前",
                    image: originalImage,
                    size: operation.originalSize
                )
                
                imageCard(
                    title: "压缩后",
                    image: compressedImage,
                    size: operation.compressedSize
                )
            }
        } else {
            // 水平布局
            HStack(spacing: 16) {
                imageCard(
                    title: "压缩前",
                    image: originalImage,
                    size: operation.originalSize
                )
                
                imageCard(
                    title: "压缩后",
                    image: compressedImage,
                    size: operation.compressedSize
                )
            }
        }
    }
    
    @ViewBuilder
    private func imageCard(title: String, image: NSImage?, size: Int64) -> some View {
        VStack(spacing: 12) {
            // 标题
            HStack {
                Text(title)
                    .font(.headline)

                Spacer()

                Text(AssetItem.formatBytes(size))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            // 图片预览
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.secondary.opacity(0.1))

                if isLoading && image == nil {
                    ProgressView()
                        .scaleEffect(1.2)
                } else if let image = image {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .cornerRadius(12)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "photo")
                            .font(.system(size: 48))
                            .foregroundColor(.secondary)

                        Text("无法加载图片")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .frame(minHeight: 400, maxHeight: 600)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity)
    }
    
    private func loadImages() async {
        isLoading = true

        // 并发加载两张图片
        await withTaskGroup(of: Void.self) { group in
            // 加载备份图片（原始图片）
            group.addTask {
                let backupExists = FileManager.default.fileExists(atPath: operation.backupPath.path)
                print("🔍 备份文件存在: \(backupExists) - \(operation.backupPath.path)")

                if backupExists {
                    if let image = NSImage(contentsOf: operation.backupPath) {
                        print("✅ 原始图片加载成功")
                        await MainActor.run {
                            self.originalImage = image
                        }
                    } else {
                        print("❌ 原始图片加载失败")
                    }
                }
            }

            // 加载当前图片（压缩后）
            group.addTask {
                let compressedExists = FileManager.default.fileExists(atPath: operation.originalPath.path)
                print("🔍 压缩文件存在: \(compressedExists) - \(operation.originalPath.path)")

                if compressedExists {
                    if let image = NSImage(contentsOf: operation.originalPath) {
                        print("✅ 压缩图片加载成功")
                        await MainActor.run {
                            self.compressedImage = image
                        }
                    } else {
                        print("❌ 压缩图片加载失败")

                        // 尝试检查文件大小
                        do {
                            let attributes = try FileManager.default.attributesOfItem(atPath: operation.originalPath.path)
                            if let fileSize = attributes[.size] as? Int64 {
                                print("📊 压缩文件大小: \(fileSize) bytes")
                            }
                        } catch {
                            print("❌ 无法获取文件属性: \(error.localizedDescription)")
                        }
                    }
                }
            }
        }

        await MainActor.run {
            print("📋 加载完成 - 原始图: \(originalImage != nil), 压缩图: \(compressedImage != nil)")
            isLoading = false
        }
    }
}

struct InfoItem: View {
    let label: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            
            Text(value)
                .font(.headline)
                .foregroundColor(color)
        }
    }
}

#Preview {
    TransactionHistoryView()
}

