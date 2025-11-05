//
//  AssetGridView.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import SwiftUI
import AppKit

/// SwiftUI 到 AppKit NSCollectionView 的桥接
struct AssetGridView: NSViewRepresentable {
    @ObservedObject var viewModel: AssetViewModel

    func makeNSView(context: Context) -> NSView {
        let containerView = NSView()

        // 先创建 AppKit 窗口控制器
        let windowController = AppKitWindowController(viewModel: viewModel)
        
        // 保存引用以便后续更新（必须在创建工具栏之前）
        context.coordinator.windowController = windowController

        // 创建工具栏（使用正确的 windowController）
        let toolbar = createToolbar(windowController: windowController)
        containerView.addSubview(toolbar)

        // 创建滚动视图
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder

        // 设置 collectionView 到滚动视图
        let collectionView = windowController.collectionView
        scrollView.documentView = collectionView

        containerView.addSubview(scrollView)

        // 设置约束
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            // 工具栏
            toolbar.topAnchor.constraint(equalTo: containerView.topAnchor),
            toolbar.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            toolbar.heightAnchor.constraint(equalToConstant: 44),

            // 滚动视图
            scrollView.topAnchor.constraint(equalTo: toolbar.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
        ])

        return containerView
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        // 当资产数据变化时，重新加载
        context.coordinator.windowController?.reloadData()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(viewModel: viewModel)
    }

    class Coordinator {
        var windowController: AppKitWindowController?
        private var previewObserver: NSObjectProtocol?
        
        init(viewModel: AssetViewModel) {
            // 监听预览通知
            previewObserver = NotificationCenter.default.addObserver(
                forName: .previewSelectedAssets,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.windowController?.previewSelectedAssets()
            }
        }
        
        deinit {
            if let observer = previewObserver {
                NotificationCenter.default.removeObserver(observer)
            }
        }
    }

    // MARK: - 私有方法

    private func createToolbar(windowController: AppKitWindowController?) -> NSView {
        let toolbar = NSView()

        // 全选按钮
        let selectAllButton = NSButton(title: "全选", target: windowController, action: #selector(AppKitWindowController.selectAll))
        selectAllButton.bezelStyle = .rounded

        // 取消全选按钮
        let deselectAllButton = NSButton(title: "取消全选", target: windowController, action: #selector(AppKitWindowController.deselectAll))
        deselectAllButton.bezelStyle = .rounded

        // 反选按钮
        let invertSelectionButton = NSButton(title: "反选", target: windowController, action: #selector(AppKitWindowController.invertSelection))
        invertSelectionButton.bezelStyle = .rounded

        // 选择大于菜单（更细粒度）
        let selectBySizeMenu = NSMenu()
        selectBySizeMenu.addItem(withTitle: "选择大于 100 KB", action: #selector(AppKitWindowController.selectBySize100KB), keyEquivalent: "")
        selectBySizeMenu.addItem(withTitle: "选择大于 500 KB", action: #selector(AppKitWindowController.selectBySize500KB), keyEquivalent: "")
        selectBySizeMenu.addItem(withTitle: "选择大于 1 MB", action: #selector(AppKitWindowController.selectBySize1MB), keyEquivalent: "")

        let selectBySizeButton = NSPopUpButton(title: "选择大于", target: nil, action: nil)
        selectBySizeButton.menu = selectBySizeMenu
        selectBySizeButton.bezelStyle = .rounded

        // 设置菜单项的目标
        for item in selectBySizeMenu.items {
            item.target = windowController
        }

        // 排序菜单
        let sortMenu = NSMenu()
        sortMenu.addItem(withTitle: "按名称 ↑", action: #selector(AppKitWindowController.sortByNameAscending), keyEquivalent: "")
        sortMenu.addItem(withTitle: "按名称 ↓", action: #selector(AppKitWindowController.sortByNameDescending), keyEquivalent: "")
        sortMenu.addItem(NSMenuItem.separator())
        sortMenu.addItem(withTitle: "按大小 ↑", action: #selector(AppKitWindowController.sortBySizeAscending), keyEquivalent: "")
        sortMenu.addItem(withTitle: "按大小 ↓", action: #selector(AppKitWindowController.sortBySizeDescending), keyEquivalent: "")
        sortMenu.addItem(NSMenuItem.separator())
        sortMenu.addItem(withTitle: "按类型 ↑", action: #selector(AppKitWindowController.sortByTypeAscending), keyEquivalent: "")
        sortMenu.addItem(withTitle: "按类型 ↓", action: #selector(AppKitWindowController.sortByTypeDescending), keyEquivalent: "")

        let sortButton = NSPopUpButton(title: "排序", target: nil, action: nil)
        sortButton.menu = sortMenu
        sortButton.bezelStyle = .rounded

        // 设置排序菜单项的目标
        for item in sortMenu.items {
            item.target = windowController
        }

        // 布局切换按钮
        let viewModeButton = NSButton(title: "切换布局", target: windowController, action: #selector(AppKitWindowController.toggleViewMode))
        viewModeButton.bezelStyle = .rounded

        // 添加到工具栏
        toolbar.addSubview(selectAllButton)
        toolbar.addSubview(deselectAllButton)
        toolbar.addSubview(invertSelectionButton)
        toolbar.addSubview(selectBySizeButton)
        toolbar.addSubview(sortButton)
        toolbar.addSubview(viewModeButton)

        // 设置约束
        selectAllButton.translatesAutoresizingMaskIntoConstraints = false
        deselectAllButton.translatesAutoresizingMaskIntoConstraints = false
        invertSelectionButton.translatesAutoresizingMaskIntoConstraints = false
        selectBySizeButton.translatesAutoresizingMaskIntoConstraints = false
        sortButton.translatesAutoresizingMaskIntoConstraints = false
        viewModeButton.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            selectAllButton.leadingAnchor.constraint(equalTo: toolbar.leadingAnchor, constant: 16),
            selectAllButton.centerYAnchor.constraint(equalTo: toolbar.centerYAnchor),

            deselectAllButton.leadingAnchor.constraint(equalTo: selectAllButton.trailingAnchor, constant: 8),
            deselectAllButton.centerYAnchor.constraint(equalTo: toolbar.centerYAnchor),

            invertSelectionButton.leadingAnchor.constraint(equalTo: deselectAllButton.trailingAnchor, constant: 8),
            invertSelectionButton.centerYAnchor.constraint(equalTo: toolbar.centerYAnchor),

            selectBySizeButton.leadingAnchor.constraint(equalTo: invertSelectionButton.trailingAnchor, constant: 16),
            selectBySizeButton.centerYAnchor.constraint(equalTo: toolbar.centerYAnchor),

            sortButton.leadingAnchor.constraint(equalTo: selectBySizeButton.trailingAnchor, constant: 8),
            sortButton.centerYAnchor.constraint(equalTo: toolbar.centerYAnchor),

            viewModeButton.trailingAnchor.constraint(equalTo: toolbar.trailingAnchor, constant: -16),
            viewModeButton.centerYAnchor.constraint(equalTo: toolbar.centerYAnchor)
        ])

        return toolbar
    }
}

/// AppKit 窗口控制器 - 专门管理 NSCollectionView 的逻辑和状态
class AppKitWindowController: NSObject {

    // MARK: - 属性

    weak var viewModel: AssetViewModel?
    let collectionView: AssetCollectionView
    private let itemIdentifier = NSUserInterfaceItemIdentifier("AssetCell")
    private let gridCellSize = CGSize(width: 200, height: 220)
    private let listCellSize = CGSize(width: 800, height: 80)
    private var currentLayout: NSCollectionViewFlowLayout?

    // MARK: - 初始化

    init(viewModel: AssetViewModel?) {
        self.viewModel = viewModel
        self.collectionView = AssetCollectionView()

        super.init()

        setupCollectionView()
        setupWindowController()
    }

    // MARK: - 设置

    private func setupCollectionView() {
        print("🔧 开始设置 CollectionView")
        
        // 配置布局（默认网格模式）
        let flowLayout = NSCollectionViewFlowLayout()
        flowLayout.itemSize = gridCellSize
        flowLayout.minimumInteritemSpacing = 16
        flowLayout.minimumLineSpacing = 16
        flowLayout.sectionInset = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        collectionView.collectionViewLayout = flowLayout
        currentLayout = flowLayout

        // 注册单元格 - 必须在设置 dataSource 之前
        print("📝 注册 AssetCell，identifier: \(itemIdentifier)")
        collectionView.register(AssetCell.self, forItemWithIdentifier: itemIdentifier)

        // 设置数据源和代理
        collectionView.dataSource = self
        collectionView.delegate = self
        print("✅ CollectionView 设置完成")

        // 外观配置
        collectionView.backgroundColors = [NSColor.controlBackgroundColor]
        // 注意：这里我们不设置 isSelectable = true，因为我们使用自定义的选择逻辑
        collectionView.allowsMultipleSelection = false
    }

    private func setupWindowController() {
        // 监听 ViewModel 的资产变化
        // 注意：这里我们依赖 SwiftUI 的 updateNSView 来处理数据变化
    }

    // MARK: - 公开方法

    /// 重新加载数据
    func reloadData() {
        collectionView.reloadData()
    }

    /// 全选
    @objc func selectAll() {
        Task { @MainActor in
            guard let viewModel = viewModel else { return }
            viewModel.selectAll()
            reloadData()
        }
    }

    /// 取消全选
    @objc func deselectAll() {
        Task { @MainActor in
            guard let viewModel = viewModel else { return }
            viewModel.deselectAll()
            reloadData()
        }
    }

    /// 反选
    @objc func invertSelection() {
        Task { @MainActor in
            guard let viewModel = viewModel else { return }
            viewModel.invertSelection()
            reloadData()
        }
    }

    /// 切换单个资产的选择状态
    func toggleSelection(for assetID: UUID) {
        Task { @MainActor in
            guard let viewModel = viewModel else { return }
            viewModel.toggleSelection(for: assetID)
            reloadData()
        }
    }

    /// 选择大于指定大小的资产
    func selectBySize(minimumMB: Double) {
        Task { @MainActor in
            guard let viewModel = viewModel else { return }
            viewModel.selectBySize(minimumMB: minimumMB)
            reloadData()
        }
    }

    // MARK: - 选择操作（用于工具栏按钮）

    @objc func selectBySize100KB() {
        Task { @MainActor in
            selectBySize(minimumMB: 0.1)  // 100 KB = 0.1 MB
        }
    }

    @objc func selectBySize500KB() {
        Task { @MainActor in
            selectBySize(minimumMB: 0.5)  // 500 KB = 0.5 MB
        }
    }

    @objc func selectBySize1MB() {
        Task { @MainActor in
            selectBySize(minimumMB: 1)
        }
    }

    // MARK: - 排序操作

    @objc func sortByNameAscending() {
        Task { @MainActor in
            guard let viewModel = viewModel else { return }
            viewModel.sortAssets(by: .name, ascending: true)
            reloadData()
        }
    }

    @objc func sortByNameDescending() {
        Task { @MainActor in
            guard let viewModel = viewModel else { return }
            viewModel.sortAssets(by: .name, ascending: false)
            reloadData()
        }
    }

    @objc func sortBySizeAscending() {
        Task { @MainActor in
            guard let viewModel = viewModel else { return }
            viewModel.sortAssets(by: .size, ascending: true)
            reloadData()
        }
    }

    @objc func sortBySizeDescending() {
        Task { @MainActor in
            guard let viewModel = viewModel else { return }
            viewModel.sortAssets(by: .size, ascending: false)
            reloadData()
        }
    }

    @objc func sortByTypeAscending() {
        Task { @MainActor in
            guard let viewModel = viewModel else { return }
            viewModel.sortAssets(by: .type, ascending: true)
            reloadData()
        }
    }

    @objc func sortByTypeDescending() {
        Task { @MainActor in
            guard let viewModel = viewModel else { return }
            viewModel.sortAssets(by: .type, ascending: false)
            reloadData()
        }
    }

    // MARK: - 视图模式切换

    @objc func toggleViewMode() {
        Task { @MainActor in
            guard let viewModel = viewModel else { return }
            viewModel.toggleViewMode()
            updateLayout(for: viewModel.viewMode)
            reloadData()
        }
    }

    private func updateLayout(for mode: ViewMode) {
        guard let layout = currentLayout else { return }
        
        switch mode {
        case .grid:
            layout.itemSize = gridCellSize
            layout.minimumInteritemSpacing = 16
            layout.minimumLineSpacing = 16
            layout.sectionInset = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        case .list:
            layout.itemSize = listCellSize
            layout.minimumInteritemSpacing = 8
            layout.minimumLineSpacing = 4
            layout.sectionInset = NSEdgeInsets(top: 8, left: 16, bottom: 8, right: 16)
        }
        
        collectionView.collectionViewLayout?.invalidateLayout()
    }

    /// 预览选中的资产
    @objc func previewSelectedAssets() {
        Task { @MainActor in
            guard let viewModel = viewModel else { return }
            let selectedAssets = viewModel.assets.filter { $0.isSelected }
            let urls = selectedAssets.map { $0.url }
            
            if urls.count == 1 {
                QuickLookManager.shared.preview(urls[0])
            } else if urls.count > 1 {
                QuickLookManager.shared.preview(urls)
            }
        }
    }
}

/// 高性能 AppKit 网格视图
class AssetCollectionView: NSCollectionView {

    // MARK: - 初始化

    init() {
        super.init(frame: .zero)
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - 公开方法

    override func reloadData() {
        // 调用父类的 reloadData 方法
        super.reloadData()
    }
}

// MARK: - NSCollectionViewDataSource & Delegate

extension AppKitWindowController: NSCollectionViewDataSource {

    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
        return viewModel?.assets.count ?? 0
    }

    func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
        guard let item = collectionView.makeItem(withIdentifier: itemIdentifier, for: indexPath) as? AssetCell else {
            print("❌ 无法创建 AssetCell，identifier: \(itemIdentifier)")
            fatalError("Failed to dequeue AssetCell")
        }

        if let asset = viewModel?.assets[indexPath.item], let viewMode = viewModel?.viewMode {
            item.configure(with: asset, viewMode: viewMode, windowController: self)
        }

        return item
    }
}

extension AppKitWindowController: NSCollectionViewDelegate {

    // 注意：由于我们使用自定义的选择逻辑（复选框），这里不需要处理 NSCollectionView 的选择事件
    // NSCollectionView 的 isSelectable 被设置为 false
}

// MARK: - AssetCell

class AssetCell: NSCollectionViewItem {

    // MARK: - UI 组件

    private let thumbnailImageView: NSImageView = {
        let imageView = NSImageView()
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.wantsLayer = true
        imageView.layer?.cornerRadius = 8
        imageView.layer?.masksToBounds = true
        imageView.layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        return imageView
    }()

    private let checkboxButton: NSButton = {
        let button = NSButton(checkboxWithTitle: "", target: nil, action: nil)
        button.wantsLayer = true
        button.layer?.shadowColor = NSColor.black.cgColor
        button.layer?.shadowOpacity = 0.3
        button.layer?.shadowOffset = CGSize(width: 0, height: -1)
        button.layer?.shadowRadius = 2
        return button
    }()

    private let fileNameLabel: NSTextField = {
        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: 12, weight: .medium)
        label.lineBreakMode = .byTruncatingMiddle
        label.maximumNumberOfLines = 2
        return label
    }()

    private let fileSizeLabel: NSTextField = {
        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: 10)
        label.textColor = .secondaryLabelColor
        return label
    }()

    private let fileTypeLabel: NSTextField = {
        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: 10, weight: .medium)
        label.textColor = .white
        label.alignment = .center
        label.wantsLayer = true
        label.layer?.cornerRadius = 4
        label.layer?.backgroundColor = NSColor.systemBlue.withAlphaComponent(0.8).cgColor
        return label
    }()
    
    // 点击区域（用于cell联动选中）
    private let clickTrackingArea: NSTrackingArea? = nil

    private var containerView: NSView!
    private var currentAsset: AssetItem?
    private var thumbnailTask: Task<Void, Never>?
    private weak var windowController: AppKitWindowController?
    private var currentViewMode: ViewMode = .grid
    private var layoutConstraints: [NSLayoutConstraint] = []
    
    // MARK: - 初始化
    
    override func loadView() {
        view = NSView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        view.layer?.cornerRadius = 12
        view.layer?.borderWidth = 2
        view.layer?.borderColor = NSColor.clear.cgColor
        
        setupLayout()
        setupClickHandling()
    }
    
    private func setupClickHandling() {
        // 创建点击手势识别器
        let clickGesture = NSClickGestureRecognizer(target: self, action: #selector(cellClicked(_:)))
        view.addGestureRecognizer(clickGesture)
    }
    
    @objc private func cellClicked(_ sender: NSClickGestureRecognizer) {
        guard let asset = currentAsset else { return }
        windowController?.toggleSelection(for: asset.id)
    }
    
    private func updateLayoutForViewMode(_ mode: ViewMode) {
        // 移除旧约束
        if !layoutConstraints.isEmpty {
            NSLayoutConstraint.deactivate(layoutConstraints)
            layoutConstraints.removeAll()
        }
        
        // 根据模式设置新约束
        switch mode {
        case .grid:
            setupGridLayout()
        case .list:
            setupListLayout()
        }
        
        currentViewMode = mode
    }
    
    private func setupLayout() {
        // 添加所有子视图
        view.addSubview(thumbnailImageView)
        view.addSubview(fileTypeLabel)  // 放在图片上方，但要在图片之后添加
        view.addSubview(checkboxButton)
        view.addSubview(fileNameLabel)
        view.addSubview(fileSizeLabel)
        
        // 禁用自动布局
        thumbnailImageView.translatesAutoresizingMaskIntoConstraints = false
        checkboxButton.translatesAutoresizingMaskIntoConstraints = false
        fileNameLabel.translatesAutoresizingMaskIntoConstraints = false
        fileSizeLabel.translatesAutoresizingMaskIntoConstraints = false
        fileTypeLabel.translatesAutoresizingMaskIntoConstraints = false
        
        // 设置约束 - 默认网格布局
        setupGridLayout()
    }
    
    private func setupGridLayout() {
        let constraints = [
            // 缩略图 - 增大空间，减少边距
            thumbnailImageView.topAnchor.constraint(equalTo: view.topAnchor, constant: 8),
            thumbnailImageView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            thumbnailImageView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            thumbnailImageView.heightAnchor.constraint(equalToConstant: 160),
            
            // 文件类型标签 - 放在图片右下角
            fileTypeLabel.trailingAnchor.constraint(equalTo: thumbnailImageView.trailingAnchor, constant: -8),
            fileTypeLabel.bottomAnchor.constraint(equalTo: thumbnailImageView.bottomAnchor, constant: -8),
            fileTypeLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 40),
            fileTypeLabel.heightAnchor.constraint(equalToConstant: 20),
            
            // 复选框 - 移到文件名左侧
            checkboxButton.topAnchor.constraint(equalTo: thumbnailImageView.bottomAnchor, constant: 8),
            checkboxButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            checkboxButton.widthAnchor.constraint(equalToConstant: 18),
            checkboxButton.heightAnchor.constraint(equalToConstant: 18),
            
            // 文件名 - 紧跟复选框
            fileNameLabel.centerYAnchor.constraint(equalTo: checkboxButton.centerYAnchor),
            fileNameLabel.leadingAnchor.constraint(equalTo: checkboxButton.trailingAnchor, constant: 4),
            fileNameLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            
            // 文件大小 - 紧凑排列
            fileSizeLabel.topAnchor.constraint(equalTo: fileNameLabel.bottomAnchor, constant: 2),
            fileSizeLabel.leadingAnchor.constraint(equalTo: fileNameLabel.leadingAnchor),
            fileSizeLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8)
        ]
        
        NSLayoutConstraint.activate(constraints)
        layoutConstraints = constraints
    }
    
    private func setupListLayout() {
        // 列表模式：水平布局
        let constraints = [
            // 缩略图 - 固定大小在左侧
            thumbnailImageView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            thumbnailImageView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            thumbnailImageView.widthAnchor.constraint(equalToConstant: 64),
            thumbnailImageView.heightAnchor.constraint(equalToConstant: 64),
            
            // 文件类型标签 - 在图片右下角
            fileTypeLabel.trailingAnchor.constraint(equalTo: thumbnailImageView.trailingAnchor, constant: -4),
            fileTypeLabel.bottomAnchor.constraint(equalTo: thumbnailImageView.bottomAnchor, constant: -4),
            fileTypeLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 30),
            fileTypeLabel.heightAnchor.constraint(equalToConstant: 16),
            
            // 复选框 - 紧跟图片
            checkboxButton.leadingAnchor.constraint(equalTo: thumbnailImageView.trailingAnchor, constant: 12),
            checkboxButton.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            checkboxButton.widthAnchor.constraint(equalToConstant: 18),
            checkboxButton.heightAnchor.constraint(equalToConstant: 18),
            
            // 文件名 - 水平排列
            fileNameLabel.leadingAnchor.constraint(equalTo: checkboxButton.trailingAnchor, constant: 8),
            fileNameLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -8),
            fileNameLabel.widthAnchor.constraint(equalToConstant: 300),
            
            // 文件大小 - 文件名下方
            fileSizeLabel.leadingAnchor.constraint(equalTo: fileNameLabel.leadingAnchor),
            fileSizeLabel.topAnchor.constraint(equalTo: fileNameLabel.bottomAnchor, constant: 2)
        ]
        
        NSLayoutConstraint.activate(constraints)
        layoutConstraints = constraints
    }
    
    // MARK: - 配置

    func configure(with asset: AssetItem, viewMode: ViewMode, windowController: AppKitWindowController) {
        currentAsset = asset
        currentViewMode = viewMode
        self.windowController = windowController
        
        // 如果视图模式改变，更新布局
        if currentViewMode != viewMode {
            updateLayoutForViewMode(viewMode)
        }

        // 设置文本信息
        fileNameLabel.stringValue = asset.fileName
        fileSizeLabel.stringValue = asset.formattedAllocatedSize
        fileTypeLabel.stringValue = asset.fileExtension.uppercased()

        // 设置复选框状态和动作
        checkboxButton.state = asset.isSelected ? .on : .off
        checkboxButton.target = self
        checkboxButton.action = #selector(checkboxClicked(_:))

        // 更新选中状态样式
        updateSelectionAppearance(isSelected: asset.isSelected)

        // 取消之前的加载任务
        thumbnailTask?.cancel()

        // 异步加载缩略图
        loadThumbnail(for: asset.url)
    }

    // MARK: - 复选框点击处理

    @objc private func checkboxClicked(_ sender: NSButton) {
        guard let asset = currentAsset else { return }
        windowController?.toggleSelection(for: asset.id)
    }
    
    // MARK: - 缩略图加载
    
    private func loadThumbnail(for url: URL) {
        // 先显示占位图
        thumbnailImageView.image = NSImage(systemSymbolName: "photo", accessibilityDescription: nil)
        
        thumbnailTask = Task.detached(priority: .userInitiated) { [weak self] in
            guard let self = self else { return }
            let thumbnail = await self.generateThumbnail(for: url)

            await MainActor.run {
                self.thumbnailImageView.image = thumbnail
            }
        }
    }
    
    private nonisolated func generateThumbnail(for url: URL) async -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return nil
        }
        
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 256
        ]
        
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        
        let size = NSSize(width: cgImage.width, height: cgImage.height)
        return NSImage(cgImage: cgImage, size: size)
    }
    
    // MARK: - 选中状态
    
    override var isSelected: Bool {
        didSet {
            updateSelectionAppearance(isSelected: isSelected)
        }
    }
    
    private func updateSelectionAppearance(isSelected: Bool) {
        view.layer?.borderColor = isSelected 
            ? NSColor.systemBlue.cgColor 
            : NSColor.clear.cgColor
        
        view.layer?.backgroundColor = isSelected
            ? NSColor.systemBlue.withAlphaComponent(0.05).cgColor
            : NSColor.controlBackgroundColor.cgColor
    }
    
    // MARK: - 清理
    
    override func prepareForReuse() {
        super.prepareForReuse()
        thumbnailTask?.cancel()
        thumbnailTask = nil
        thumbnailImageView.image = nil
        currentAsset = nil
    }
}

