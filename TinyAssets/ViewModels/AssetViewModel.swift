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
    
    // 错误处理
    @Published var showErrorAlert = false
    @Published var errorTitle: String = ""
    @Published var errorMessage: String = ""
    
    // 工具安装指引
    @Published var showInstallGuide = false
    @Published var missingTools: [ToolInstallationGuide] = []
    
    // 压缩进度弹窗
    @Published var showCompressionProgress = false
    
    // 压缩历史统计
    @Published var skippedAssetsCount: Int = 0
    
    // MARK: - 服务
    
    private let historyManager: CompressionHistoryManager
    private let scanner: AssetScanner
    private var scanTask: Task<Void, Never>?
    let compressionViewModel: CompressionViewModel

    var compressionHistoryManager: CompressionHistoryManager {
        historyManager
    }
    
    // MARK: - 初始化
    
    init() {
        // 初始化历史管理器
        do {
            self.historyManager = try CompressionHistoryManager()
        } catch {
            print("⚠️ 初始化压缩历史管理器失败: \(error.localizedDescription)")
            fatalError("无法初始化压缩历史管理器")
        }
        
        // 初始化扫描器（传递历史管理器）
        self.scanner = AssetScanner(historyManager: historyManager)
        
        // 初始化压缩视图模型（传递历史管理器）
        self.compressionViewModel = CompressionViewModel(historyManager: historyManager)
    }
    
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
        skippedAssetsCount = 0
        
        // 启动新的扫描任务
        scanTask = Task { @MainActor in
            for await asset in await scanner.scanDirectory(directoryURL, skipCompressed: true) {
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
            
            // 获取跳过的文件数量
            skippedAssetsCount = await scanner.getSkippedCount()

            // 扫描完成后需要完全重新加载界面以显示新数据
            notifyGridNeedsReload()

            // 显示完成消息
            if !assets.isEmpty {
                let totalSize = AssetItem.formatBytes(assets.totalAllocatedSize)
                var message = "扫描完成：发现 \(assets.count) 个图像资产，总大小 \(totalSize)"
                if skippedAssetsCount > 0 {
                    message += "\n（已跳过 \(skippedAssetsCount) 个已压缩文件）"
                }
                showAlertMessage(message)
            } else {
                var message = "未找到任何图像资产"
                if skippedAssetsCount > 0 {
                    message += "\n（已跳过 \(skippedAssetsCount) 个已压缩文件）"
                }
                showAlertMessage(message)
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
        // 视图模式变化需要完全重新加载界面
        notifyGridNeedsReload()
    }
    
    /// 更新选择统计
    private func updateSelectionStatistics() {
        statistics.selectedCount = assets.filter { $0.isSelected }.count
        statistics.selectedTotalSize = assets.selected.totalAllocatedSize
    }

    /// 发送重新加载通知（用于需要完全刷新界面的情况）
    private func notifyGridNeedsReload() {
        NotificationCenter.default.post(name: NSNotification.Name("AssetGridNeedsReload"), object: nil)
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
        // 排序后需要完全重新加载界面
        notifyGridNeedsReload()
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
    
    /// 开始压缩（带预检查）
    func startCompression() {
        Task {
            print("🚀 用户点击「压缩选中」")
            
            // 1. 执行预检查
            let preflightResult = await PreflightChecker.shared.performPreflightCheck(assets: assets)
            
            guard preflightResult.canCompress else {
                // 预检查失败，显示错误弹窗
                print("❌ 预检查失败：\(preflightResult.reason ?? "未知原因")")
                
                // 检查是否需要显示工具安装指引
                let toolStatus = preflightResult.toolStatus
                var tools: [ToolInstallationGuide] = []
                if !toolStatus.pngquantAvailable {
                    tools.append(.pngquant)
                }
                if !toolStatus.cjpegAvailable {
                    tools.append(.mozjpeg)
                }
                
                if !tools.isEmpty {
                    // 显示工具安装指引
                    missingTools = tools
                    errorTitle = "缺少压缩工具"
                    errorMessage = preflightResult.reason ?? "请安装必要的压缩工具"
                    showInstallGuide = true
                } else {
                    // 显示普通错误提示
                    showError(title: "无法开始压缩", message: preflightResult.reason ?? "未知错误")
                }
                return
            }
            
            print("✅ 预检查通过，开始压缩...")
            
            // 2. 显示压缩进度弹窗
            showCompressionProgress = true
            let compressionStartTime = Date()
            
            // 3. 开始压缩
            do {
                guard let projectRoot = selectedDirectoryURL else {
                    showError(title: "压缩失败", message: "未选择项目目录")
                    showCompressionProgress = false
                    return
                }
                
                try await compressionViewModel.startCompression(
                    assets: assets,
                    projectRoot: projectRoot
                )
                
                // 4. 更新资产状态和统计
                updateCompressionStatistics()
                
                // 5. 计算压缩耗时
                let compressionDuration = Date().timeIntervalSince(compressionStartTime)
                let minDisplayTime: TimeInterval = 0.75
                let remainingTime = max(0, minDisplayTime - compressionDuration)
                
                // 等待最短显示时间
                if remainingTime > 0 {
                    try await Task.sleep(nanoseconds: UInt64(remainingTime * 1_000_000_000))
                }
                
                // 6. 关闭进度弹窗
                showCompressionProgress = false
                
                // 7. 显示压缩结果（如果需要）
                let results = compressionViewModel.compressionResults
                let successCount = results.filter { $0.success }.count
                let failedCount = results.filter { !$0.success }.count
                
                if failedCount > 0 {
                    let message = """
                    压缩完成
                    
                    成功：\(successCount) 个
                    失败：\(failedCount) 个
                    
                    请查看控制台日志了解详细信息
                    """
                    showError(title: "部分文件压缩失败", message: message)
                } else {
                    print("✅ 全部压缩成功：\(successCount) 个文件")
                }
                
            } catch {
                // 捕获压缩过程中的错误
                print("❌ 压缩过程出错：\(error.localizedDescription)")
                
                // 确保最短显示时间
                let compressionDuration = Date().timeIntervalSince(compressionStartTime)
                let minDisplayTime: TimeInterval = 0.75
                let remainingTime = max(0, minDisplayTime - compressionDuration)
                
                if remainingTime > 0 {
                    try? await Task.sleep(nanoseconds: UInt64(remainingTime * 1_000_000_000))
                }
                
                showCompressionProgress = false
                showError(title: "压缩失败", message: error.localizedDescription)
            }
        }
    }
    
    /// 显示错误弹窗
    private func showError(title: String, message: String) {
        errorTitle = title
        errorMessage = message
        showErrorAlert = true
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

        // 压缩完成后需要重新加载界面以显示状态更新
        notifyGridNeedsReload()
    }
    
    // MARK: - 压缩历史管理
    
    /// 清空当前项目的压缩历史
    func clearCompressionHistory() {
        guard let projectRoot = selectedDirectoryURL else {
            showError(title: "清空失败", message: "未选择项目目录")
            return
        }
        
        Task {
            do {
                try await historyManager.clearProject(at: projectRoot)
                
                // 重置跳过计数
                await MainActor.run {
                    skippedAssetsCount = 0
                    showAlertMessage("已清空当前项目的压缩历史")
                }
            } catch {
                await MainActor.run {
                    showError(title: "清空失败", message: error.localizedDescription)
                }
            }
        }
    }
    
    /// 获取当前项目的压缩历史统计
    func getCompressionHistoryStats() async -> (recordCount: Int, lastUpdated: Date?)? {
        guard let projectRoot = selectedDirectoryURL else {
            return nil
        }
        
        return await historyManager.getProjectStats(for: projectRoot)
    }
}

