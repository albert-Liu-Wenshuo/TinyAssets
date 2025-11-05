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
    
    var body: some View {
        VStack(spacing: 0) {
            // 工具栏
            ToolbarView(viewModel: viewModel, showTransactionHistory: $showTransactionHistory)
                .padding()
            
            Divider()
            
            // 统计面板
            StatisticsPanel(statistics: viewModel.statistics)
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
        .sheet(isPresented: $showTransactionHistory) {
            TransactionHistoryView()
        }
    }
}

// MARK: - 工具栏

struct ToolbarView: View {
    @ObservedObject var viewModel: AssetViewModel
    @Binding var showTransactionHistory: Bool
    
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

#Preview {
    ContentView()
}

