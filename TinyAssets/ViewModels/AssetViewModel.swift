//
//  AssetViewModel.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation
import SwiftUI

/// 视图模式枚举
enum ViewMode: String {
    case grid = "网格"
    case list = "列表"
}

/// 资产视图模型
@MainActor
class AssetViewModel: ObservableObject {
    
    // MARK: - Published 属性
    
    @Published var assets: [AssetItem] = []
    @Published var statistics = StatisticsData()
    @Published var selectedDirectoryURL: URL?
    @Published var alertMessage: String?
    @Published var showAlert = false
    @Published var viewMode: ViewMode = .grid
    
    // MARK: - 服务
    
    private let scanner = AssetScanner()
    private var scanTask: Task<Void, Never>?
    let compressionViewModel = CompressionViewModel()
    
    // MARK: - 初始化
    
    init() {}
    
    // MARK: - 扫描相关
    
    /// 选择目录
    func selectDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "选择 Xcode 项目目录"
        
        panel.begin { [weak self] response in
            guard let self = self, response == .OK, let url = panel.url else {
                return
            }
            
            Task { @MainActor in
                self.selectedDirectoryURL = url
            }
        }
    }
    
    /// 开始扫描
    func startScan() {
        guard let directoryURL = selectedDirectoryURL else {
            showAlertMessage("请先选择一个目录")
            return
        }
        
        // 取消之前的扫描
        scanTask?.cancel()
        
        // 重置数据
        assets.removeAll()
        statistics.resetAll()
        statistics.scanningInProgress = true
        
        // 启动新的扫描任务
        scanTask = Task { @MainActor in
            for await asset in await scanner.scanDirectory(directoryURL) {
                // 添加到资产列表
                assets.append(asset)
                
                // 更新统计
                statistics.totalAssetsFound = assets.count
                
                // 检查是否被取消
                if Task.isCancelled {
                    break
                }
            }
            
            // 扫描完成
            statistics.scanningInProgress = false
            
            // 显示完成消息
            if !assets.isEmpty {
                let totalSize = AssetItem.formatBytes(assets.totalAllocatedSize)
                showAlertMessage("扫描完成：发现 \(assets.count) 个图像资产，总大小 \(totalSize)")
            } else {
                showAlertMessage("未找到任何图像资产")
            }
        }
    }
    
    /// 停止扫描
    func stopScan() {
        Task {
            await scanner.cancelScan()
            scanTask?.cancel()
        }
        statistics.scanningInProgress = false
    }
    
    // MARK: - 选择相关
    
    /// 切换资产选择状态
    func toggleSelection(for assetID: UUID) {
        if let index = assets.firstIndex(where: { $0.id == assetID }) {
            assets[index].isSelected.toggle()
            updateSelectionStatistics()
        }
    }
    
    /// 全选
    func selectAll() {
        for index in assets.indices {
            assets[index].isSelected = true
        }
        updateSelectionStatistics()
    }
    
    /// 取消全选
    func deselectAll() {
        for index in assets.indices {
            assets[index].isSelected = false
        }
        updateSelectionStatistics()
    }
    
    /// 反选
    func invertSelection() {
        for index in assets.indices {
            assets[index].isSelected.toggle()
        }
        updateSelectionStatistics()
    }
    
    /// 根据大小选择（选择大于或等于指定大小的资产）
    /// - Parameter minimumMB: 最小大小（十进制 MB，与 ByteCountFormatter.file 一致）
    /// - Note: 使用十进制单位：1 MB = 1,000,000 字节（不是 1,048,576）
    func selectBySize(minimumMB: Double) {
        // 使用十进制单位（与 ByteCountFormatter.file 格式一致）
        // 这样可以确保显示为 "1.0 MB" 的文件在选择 ">= 1 MB" 时会被选中
        let minimumBytes = Int64(minimumMB * 1000 * 1000)
        for index in assets.indices {
            assets[index].isSelected = assets[index].allocatedSize >= minimumBytes
        }
        updateSelectionStatistics()
    }
    
    /// 切换视图模式
    func toggleViewMode() {
        viewMode = viewMode == .grid ? .list : .grid
    }
    
    /// 更新选择统计
    private func updateSelectionStatistics() {
        statistics.selectedCount = assets.filter { $0.isSelected }.count
        statistics.selectedTotalSize = assets.selected.totalAllocatedSize
    }
    
    // MARK: - 排序
    
    enum SortOption {
        case name
        case size
        case type
    }
    
    /// 排序资产
    func sortAssets(by option: SortOption, ascending: Bool = true) {
        switch option {
        case .name:
            assets.sort { ascending ? $0.fileName < $1.fileName : $0.fileName > $1.fileName }
        case .size:
            assets.sort { ascending ? $0.allocatedSize < $1.allocatedSize : $0.allocatedSize > $1.allocatedSize }
        case .type:
            assets.sort { ascending ? $0.fileExtension < $1.fileExtension : $0.fileExtension > $1.fileExtension }
        }
    }
    
    // MARK: - 筛选
    
    /// 按类型筛选
    func filterByType(_ type: String?) -> [AssetItem] {
        guard let type = type?.lowercased() else {
            return assets
        }
        return assets.filter { $0.fileExtension == type }
    }
    
    // MARK: - 辅助方法
    
    /// 显示警告消息
    private func showAlertMessage(_ message: String) {
        alertMessage = message
        showAlert = true
    }
    
    /// 获取资产通过 ID
    func asset(for id: UUID) -> AssetItem? {
        return assets.first { $0.id == id }
    }
    
    // MARK: - 压缩相关
    
    /// 开始压缩
    func startCompression() {
        Task {
            await compressionViewModel.startCompression(assets: assets)
            
            // 更新资产状态和统计
            updateCompressionStatistics()
        }
    }
    
    /// 更新压缩统计
    func updateCompressionStatistics() {
        let results = compressionViewModel.compressionResults
        
        statistics.completedCount = results.filter { $0.success }.count
        statistics.failedCount = results.filter { !$0.success }.count
        statistics.totalSavings = results.totalSavings
        
        // 更新每个资产的状态
        for result in results {
            if let index = assets.firstIndex(where: { $0.id == result.assetID }) {
                if result.success {
                    assets[index].status = .completed
                    assets[index].fileSizeDelta = result.savedBytes
                } else {
                    assets[index].status = .failed
                }
            }
        }
    }
}

