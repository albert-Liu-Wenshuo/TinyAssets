//
//  QuickLookManager.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation
import Quartz
import AppKit

/// Quick Look 管理器
/// 集成 macOS 原生 Quick Look 功能，提供高速全尺寸预览
class QuickLookManager: NSObject {
    
    // MARK: - 单例
    
    static let shared = QuickLookManager()
    
    private override init() {
        super.init()
    }
    
    // MARK: - 属性
    
    private var previewPanel: QLPreviewPanel?
    private var previewItems: [URL] = []
    private var currentIndex: Int = 0
    
    // MARK: - 公开方法
    
    /// 预览单个文件
    /// - Parameter url: 文件 URL
    func preview(_ url: URL) {
        previewItems = [url]
        currentIndex = 0
        showPreviewPanel()
    }
    
    /// 预览多个文件
    /// - Parameters:
    ///   - urls: 文件 URL 列表
    ///   - startIndex: 起始索引
    func preview(_ urls: [URL], startingAt startIndex: Int = 0) {
        previewItems = urls
        currentIndex = max(0, min(startIndex, urls.count - 1))
        showPreviewPanel()
    }
    
    /// 切换 Quick Look 面板显示状态
    func togglePreviewPanel() {
        if let panel = QLPreviewPanel.shared(), panel.isVisible {
            panel.orderOut(nil)
        } else {
            showPreviewPanel()
        }
    }
    
    /// 关闭 Quick Look 面板
    func closePreviewPanel() {
        if let panel = QLPreviewPanel.shared(), panel.isVisible {
            panel.orderOut(nil)
        }
    }
    
    // MARK: - 私有方法
    
    private func showPreviewPanel() {
        guard !previewItems.isEmpty else { return }
        
        let panel = QLPreviewPanel.shared()
        panel?.dataSource = self
        panel?.delegate = self
        panel?.currentPreviewItemIndex = currentIndex
        panel?.makeKeyAndOrderFront(nil)
        
        previewPanel = panel
    }
}

// MARK: - QLPreviewPanelDataSource

extension QuickLookManager: QLPreviewPanelDataSource {
    
    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        return previewItems.count
    }
    
    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
        guard index >= 0 && index < previewItems.count else {
            return nil
        }
        return previewItems[index] as NSURL
    }
}

// MARK: - QLPreviewPanelDelegate

extension QuickLookManager: QLPreviewPanelDelegate {
    
    func previewPanel(_ panel: QLPreviewPanel!, handle event: NSEvent!) -> Bool {
        // 处理键盘事件
        if event.type == .keyDown {
            // ESC 键关闭预览
            if event.keyCode == 53 {
                panel.orderOut(nil)
                return true
            }
        }
        return false
    }
    
    func previewPanel(_ panel: QLPreviewPanel!, sourceFrameOnScreenFor item: QLPreviewItem!) -> NSRect {
        // 返回源视图的屏幕坐标，用于动画效果
        // 这里返回屏幕中心
        if let screen = NSScreen.main {
            let screenRect = screen.visibleFrame
            let size = NSSize(width: 200, height: 200)
            let origin = NSPoint(
                x: screenRect.midX - size.width / 2,
                y: screenRect.midY - size.height / 2
            )
            return NSRect(origin: origin, size: size)
        }
        return .zero
    }
}

// MARK: - 扩展：AssetCollectionView 集成

extension AssetCollectionView {
    
    /// 响应空格键预览
    override func keyDown(with event: NSEvent) {
        // 空格键触发 Quick Look
        if event.keyCode == 49 { // 空格键
            previewSelectedItems()
        } else {
            super.keyDown(with: event)
        }
    }
    
    /// 预览选中的项目
    private func previewSelectedItems() {
        // 通过通知中心触发预览
        NotificationCenter.default.post(name: .previewSelectedAssets, object: nil)
    }
    
    /// 接受 Quick Look 面板
    override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool {
        return true
    }
    
    /// 开始 Quick Look 面板控制
    override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) {
        panel.dataSource = QuickLookManager.shared
        panel.delegate = QuickLookManager.shared
    }
    
    /// 结束 Quick Look 面板控制
    override func endPreviewPanelControl(_ panel: QLPreviewPanel!) {
        panel.dataSource = nil
        panel.delegate = nil
    }
}

