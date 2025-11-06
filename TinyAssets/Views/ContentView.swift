//
//  ContentView.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = AssetViewModel()
    @State private var showTransactionHistory = false
    @State private var shouldShowTransactionHistoryAfterCompression = false
    @State private var showClearHistoryConfirmation = false
    
    var body: some View {
        VStack(spacing: 0) {
            // 工具栏
            ToolbarView(
                viewModel: viewModel,
                showTransactionHistory: $showTransactionHistory,
                showClearHistoryConfirmation: $showClearHistoryConfirmation
            )
                .padding()
            
            Divider()
            
            // 统计面板
            StatisticsPanel(
                statistics: viewModel.statistics,
                skippedCount: viewModel.skippedAssetsCount
            )
                .padding()
            
            Divider()
            
            // 主内容区域
            if viewModel.assets.isEmpty {
                EmptyStateView(viewModel: viewModel)
            } else {
                AssetGridView(viewModel: viewModel)
            }
        }
        .frame(minWidth: 900, minHeight: 600)
        .alert(isPresented: $viewModel.showAlert) {
            Alert(
                title: Text("提示"),
                message: Text(viewModel.alertMessage ?? ""),
                dismissButton: .default(Text("确定"))
            )
        }
        .alert(isPresented: $viewModel.showErrorAlert) {
            Alert(
                title: Text(viewModel.errorTitle),
                message: Text(viewModel.errorMessage),
                dismissButton: .default(Text("确定"))
            )
        }
        .alert("清空压缩历史", isPresented: $showClearHistoryConfirmation) {
            Button("取消", role: .cancel) { }
            Button("清空", role: .destructive) {
                viewModel.clearCompressionHistory()
            }
        } message: {
            Text("确定要清空当前项目的压缩历史吗？\n\n清空后，下次扫描时将不会跳过任何已压缩的文件。")
        }
        .sheet(isPresented: $showTransactionHistory) {
            TransactionHistoryView(
                historyManager: viewModel.compressionHistoryManager,
                projectRoot: viewModel.selectedDirectoryURL
            )
        }
        .sheet(isPresented: $viewModel.showInstallGuide) {
            ToolInstallationGuideView(tools: viewModel.missingTools)
        }
        .sheet(isPresented: $viewModel.showCompressionProgress) {
            CompressionProgressView(
                viewModel: viewModel.compressionViewModel
            )
            .interactiveDismissDisabled() // 阻止用户手动关闭
        }
        .onChange(of: viewModel.showCompressionProgress) { isShowing in
            // 当压缩进度弹窗关闭时，自动打开事务历史
            if !isShowing && shouldShowTransactionHistoryAfterCompression {
                shouldShowTransactionHistoryAfterCompression = false
                // 延迟一帧确保弹窗完全关闭
                DispatchQueue.main.async {
                    showTransactionHistory = true
                }
            }
        }
        .onChange(of: viewModel.compressionViewModel.isCompressing) { isCompressing in
            // 当压缩开始时，标记需要在完成后显示事务历史
            if isCompressing {
                shouldShowTransactionHistoryAfterCompression = true
            }
        }
    }
}

// MARK: - 工具栏

struct ToolbarView: View {
    @ObservedObject var viewModel: AssetViewModel
    @Binding var showTransactionHistory: Bool
    @Binding var showClearHistoryConfirmation: Bool
    
    var body: some View {
        HStack(spacing: 12) {
            // 选择目录按钮
            Button(action: {
                viewModel.selectDirectory()
            }) {
                Label("选择目录", systemImage: "folder")
            }
            .buttonStyle(.borderedProminent)
            
            // 显示选中的目录
            if let url = viewModel.selectedDirectoryURL {
                Text(url.path)
                    .font(.system(.body, design: .monospaced))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else {
                Text("未选择目录")
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // 清空压缩历史按钮
            Button(action: {
                showClearHistoryConfirmation = true
            }) {
                Label("清空压缩历史", systemImage: "trash")
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.selectedDirectoryURL == nil || viewModel.skippedAssetsCount == 0)
            .help("清空当前项目的压缩历史记录")
            
            // 事务历史按钮
            Button(action: {
                showTransactionHistory = true
            }) {
                Label("事务历史", systemImage: "clock.arrow.circlepath")
            }
            .buttonStyle(.bordered)
            
            // 压缩按钮
            Button(action: {
                viewModel.startCompression()
            }) {
                Label("压缩选中", systemImage: "arrow.down.circle")
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.statistics.selectedCount == 0 || viewModel.compressionViewModel.isCompressing)
            
            // 扫描按钮
            if viewModel.statistics.scanningInProgress {
                Button(action: {
                    viewModel.stopScan()
                }) {
                    Label("停止扫描", systemImage: "stop.circle")
                }
                .buttonStyle(.bordered)
                
                ProgressView()
                    .scaleEffect(0.7)
            } else {
                Button(action: {
                    viewModel.startScan()
                }) {
                    Label("开始扫描", systemImage: "magnifyingglass")
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.selectedDirectoryURL == nil)
            }
        }
    }
}

// MARK: - 统计面板

struct StatisticsPanel: View {
    let statistics: StatisticsData
    let skippedCount: Int
    
    var body: some View {
        HStack(spacing: 30) {
            // 总资产数
            StatisticItem(
                title: "总资产数",
                value: "\(statistics.totalAssetsFound)",
                icon: "photo.on.rectangle.angled"
            )
            
            Divider()
                .frame(height: 30)
            
            // 已选择
            StatisticItem(
                title: "已选择",
                value: "\(statistics.selectedCount)",
                icon: "checkmark.circle"
            )
            
            Divider()
                .frame(height: 30)
            
            // 已选大小
            StatisticItem(
                title: "已选大小",
                value: statistics.formattedSelectedSize,
                icon: "tray.full"
            )
            
            Divider()
                .frame(height: 30)
            
            // 节省空间
            StatisticItem(
                title: "节省空间",
                value: statistics.formattedTotalSavings,
                icon: "arrow.down.circle",
                valueColor: statistics.totalSavings > 0 ? .green : nil
            )
            
            if statistics.totalSavings > 0 {
                Text("(\(statistics.formattedCompressionRatio))")
                    .font(.caption)
                    .foregroundColor(.green)
            }
            
            // 已跳过（如果有）
            if skippedCount > 0 {
                Divider()
                    .frame(height: 30)
                
                StatisticItem(
                    title: "已跳过",
                    value: "\(skippedCount)",
                    icon: "forward.fill",
                    valueColor: .orange
                )
            }
            
            Spacer()
        }
    }
}

struct StatisticItem: View {
    let title: String
    let value: String
    let icon: String
    var valueColor: Color? = nil
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(.accentColor)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text(value)
                    .font(.headline)
                    .foregroundColor(valueColor)
            }
        }
    }
}

// MARK: - 空状态视图

struct EmptyStateView: View {
    @ObservedObject var viewModel: AssetViewModel
    
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 80))
                .foregroundColor(.secondary)
            
            Text("开始扫描")
                .font(.title)
                .fontWeight(.semibold)
            
            Text("选择一个 Xcode 项目目录并开始扫描以查找图像资产")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            Button(action: {
                viewModel.selectDirectory()
            }) {
                Label("选择目录", systemImage: "folder")
                    .font(.headline)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}


struct StatusBadge: View {
    let status: AssetStatus
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: statusIcon)
                .font(.caption)
            
            Text(statusText)
                .font(.caption)
        }
        .foregroundColor(statusColor)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(statusColor.opacity(0.1))
        .cornerRadius(6)
    }
    
    private var statusIcon: String {
        switch status {
        case .indexed: return "circle"
        case .selected: return "checkmark.circle"
        case .compressing: return "arrow.clockwise"
        case .completed: return "checkmark.circle.fill"
        case .failed: return "xmark.circle.fill"
        case .reverted: return "arrow.uturn.backward"
        }
    }
    
    private var statusText: String {
        switch status {
        case .indexed: return "已索引"
        case .selected: return "已选择"
        case .compressing: return "压缩中"
        case .completed: return "已完成"
        case .failed: return "失败"
        case .reverted: return "已还原"
        }
    }
    
    private var statusColor: Color {
        switch status {
        case .indexed: return .secondary
        case .selected: return .blue
        case .compressing: return .orange
        case .completed: return .green
        case .failed: return .red
        case .reverted: return .purple
        }
    }
}

// MARK: - 工具安装指引视图

struct ToolInstallationGuideView: View {
    let tools: [ToolInstallationGuide]
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        VStack(spacing: 0) {
            // 标题栏
            HStack {
                Image(systemName: "wrench.and.screwdriver")
                    .font(.title2)
                    .foregroundColor(.accentColor)
                
                Text("压缩工具安装指引")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Spacer()
                
                Button(action: {
                    dismiss()
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding()
            
            Divider()
            
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // 说明
                    VStack(alignment: .leading, spacing: 8) {
                        Text("TinyAssets 需要以下压缩工具才能工作：")
                            .font(.body)
                        
                        Text("这些工具是开源的、免费的，并且被广泛使用。")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal)
                    .padding(.top)
                    
                    // 工具列表
                    ForEach(tools, id: \.toolName) { tool in
                        ToolInstallCard(tool: tool)
                    }
                    
                    // 安装步骤
                    InstallationStepsView()
                    
                    // 底部提示
                    VStack(alignment: .leading, spacing: 8) {
                        Text("💡 提示")
                            .font(.headline)
                        
                        Text("安装完成后，请重启 TinyAssets 或点击「刷新检测」按钮")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color.accentColor.opacity(0.1))
                    .cornerRadius(12)
                    .padding(.horizontal)
                }
                .padding(.bottom)
            }
            
            Divider()
            
            // 底部按钮
            HStack {
                Button(action: {
                    Task {
                        await PreflightChecker.shared.clearCache()
                        // 重新检测
                        let _ = await PreflightChecker.shared.getToolStatus(forceRefresh: true)
                    }
                }) {
                    Label("刷新检测", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                
                Spacer()
                
                Button(action: {
                    dismiss()
                }) {
                    Text("关闭")
                        .frame(minWidth: 80)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
        .frame(width: 600, height: 500)
    }
}

struct ToolInstallCard: View {
    let tool: ToolInstallationGuide
    @State private var copied = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 工具名称
            HStack {
                Image(systemName: "cube.box")
                    .foregroundColor(.accentColor)
                
                Text(tool.toolName)
                    .font(.headline)
                
                Spacer()
            }
            
            // 描述
            Text(tool.description)
                .font(.caption)
                .foregroundColor(.secondary)
            
            // 安装命令
            HStack {
                Text(tool.installCommand)
                    .font(.system(.body, design: .monospaced))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.secondary.opacity(0.1))
                    .cornerRadius(8)
                
                Button(action: {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(tool.installCommand, forType: .string)
                    copied = true
                    
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        copied = false
                    }
                }) {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        .foregroundColor(copied ? .green : .accentColor)
                }
                .buttonStyle(.plain)
                .help("复制命令")
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.05))
        .cornerRadius(12)
        .padding(.horizontal)
    }
}

struct InstallationStepsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("安装步骤")
                .font(.headline)
            
            VStack(alignment: .leading, spacing: 12) {
                StepRow(
                    number: 1,
                    title: "安装 Homebrew（如果还没有）",
                    command: "/bin/bash -c \"$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\"",
                    description: "Homebrew 是 macOS 的包管理器"
                )
                
                StepRow(
                    number: 2,
                    title: "安装压缩工具",
                    command: nil,
                    description: "复制上方的安装命令到终端执行"
                )
                
                StepRow(
                    number: 3,
                    title: "验证安装",
                    command: "pngquant --version && cjpeg -version",
                    description: "确认工具已正确安装"
                )
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.05))
        .cornerRadius(12)
        .padding(.horizontal)
    }
}

struct StepRow: View {
    let number: Int
    let title: String
    let command: String?
    let description: String
    @State private var copied = false
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // 步骤编号
            Text("\(number)")
                .font(.headline)
                .foregroundColor(.white)
                .frame(width: 28, height: 28)
                .background(Color.accentColor)
                .clipShape(Circle())
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                if let command = command {
                    HStack {
                        Text(command)
                            .font(.system(.caption, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.secondary.opacity(0.1))
                            .cornerRadius(6)
                        
                        Button(action: {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(command, forType: .string)
                            copied = true
                            
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                copied = false
                            }
                        }) {
                            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                                .font(.caption)
                                .foregroundColor(copied ? .green : .accentColor)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 4)
                }
            }
        }
    }
}

// MARK: - 压缩进度弹窗

struct CompressionProgressView: View {
    @ObservedObject var viewModel: CompressionViewModel
    @State private var animatedProgress: Double = 0
    
    private var progress: CompressionProgress {
        viewModel.compressionProgress
    }
    
    var body: some View {
        VStack(spacing: 24) {
            // 标题
            Text("正在压缩文件")
                .font(.title2)
                .fontWeight(.semibold)
            
            // 进度信息
            VStack(spacing: 16) {
                // 进度条（确保值在 0...1 范围内）
                ProgressView(value: min(max(animatedProgress, 0), 1))
                    .progressViewStyle(.linear)
                    .scaleEffect(x: 1, y: 2, anchor: .center)
                    .animation(.linear(duration: 0.3), value: animatedProgress)
                
                // 进度文本
                HStack {
                    Text("已处理: \(progress.completedCount + progress.failedCount) / \(progress.totalAssets)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Text("\(Int(min(max(animatedProgress, 0), 1) * 100))%")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.accentColor)
                        .contentTransition(.numericText())
                }
                
                // 详细信息
                VStack(spacing: 8) {
                    if progress.completedCount > 0 {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                            Text("成功: \(progress.completedCount) 个")
                                .font(.caption)
                        }
                        .transition(.opacity.combined(with: .scale))
                    }
                    
                    if progress.failedCount > 0 {
                        HStack {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.red)
                            Text("失败: \(progress.failedCount) 个")
                                .font(.caption)
                        }
                        .transition(.opacity.combined(with: .scale))
                    }
                    
                    if !progress.currentMessage.isEmpty {
                        Text(progress.currentMessage)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .id(progress.currentMessage) // 用于触发动画
                            .transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.3), value: progress.completedCount)
                .animation(.easeInOut(duration: 0.3), value: progress.failedCount)
            }
            
            // 提示信息
            Text("压缩完成后将自动打开事务历史")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(32)
        .frame(width: 400)
        .onChange(of: viewModel.compressionProgress) { newProgress in
            // 当进度对象变化时，更新动画进度
            let progressValue = newProgress.progress
            withAnimation(.linear(duration: 0.3)) {
                animatedProgress = progressValue
            }
        }
        .onAppear {
            // 初始化动画进度
            animatedProgress = progress.progress
        }
    }
}

#Preview {
    ContentView()
}

