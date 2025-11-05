# TinyAssets 文件指引

## 文件结构总览

```
TinyAssets/
├── .cursorrules                      # 开发规范（必读）
├── README.md                         # 项目说明
├── CHANGELOG.md                      # 更新日志
│
├── TinyAssets/                       # 主应用目录
│   ├── TinyAssetsApp.swift          # 应用入口
│   ├── TinyAssets.entitlements      # 权限配置
│   │
│   ├── Models/                       # 数据模型层
│   │   ├── AssetItem.swift          # 资产数据结构
│   │   ├── TransactionLog.swift     # 事务日志
│   │   ├── CompressionResult.swift  # 压缩结果
│   │   └── StatisticsData.swift     # 统计数据
│   │
│   ├── Services/                     # 业务逻辑层
│   │   ├── AssetScanner.swift       # 文件扫描服务
│   │   ├── CompressionEngine.swift  # 压缩引擎
│   │   ├── TransactionManager.swift # 事务管理器
│   │   ├── PNGQuantWrapper.swift    # PNG 压缩包装器
│   │   ├── MozJPEGWrapper.swift     # JPEG 压缩包装器
│   │   └── QuickLookManager.swift   # 快速预览管理
│   │
│   ├── ViewModels/                   # 视图模型层
│   │   ├── AssetViewModel.swift     # 资产视图模型
│   │   └── CompressionViewModel.swift # 压缩视图模型
│   │
│   ├── Views/                        # 用户界面层
│   │   ├── ContentView.swift        # 主视图
│   │   ├── AssetGridView.swift      # 网格视图
│   │   └── TransactionHistoryView.swift # 事务历史
│   │
│   └── plans/                        # 技术文档
│       ├── guide/                    # 开发指引（本文档）
│       │   ├── architecture-guide.md # 架构指引
│       │   ├── file-guide.md        # 文件指引（本文档）
│       │   ├── code-guide.md        # 代码指引
│       │   └── workflow-guide.md    # 功能流程指引
│       ├── idea.md                   # 原始技术蓝图
│       ├── technical-spec.md         # 技术规范
│       ├── performance-guide.md      # 性能指南
│       └── implementation-summary.md # 实施总结
│
└── TinyAssets.xcodeproj/             # Xcode 项目文件
```

---

## 核心文件详解

### 1. 数据模型层 (Models/)

#### AssetItem.swift
**用途**：资产数据结构，是整个应用的核心数据模型

**关键内容**：
```swift
struct AssetItem: Identifiable, Codable, Hashable {
    let id: UUID                      // 唯一标识符
    let url: URL                      // 文件路径
    let logicalSize: Int64           // 逻辑大小
    let allocatedSize: Int64         // 物理分配大小
    var fileSizeDelta: Int64 = 0     // 压缩节省的字节数
    var isSelected: Bool = false     // 选中状态
    var status: AssetStatus = .indexed // 处理状态
}
```

**何时修改**：
- 添加新的资产属性（如文件类型、修改日期）
- 添加新的计算属性（如压缩率计算）

**依赖关系**：
- 被所有 ViewModel 使用
- 被 AssetGridView 渲染
- 被 TransactionLog 引用

---

#### TransactionLog.swift
**用途**：事务日志，支持完整的回滚机制

**关键内容**：
```swift
struct TransactionLog: Codable {
    let transactionID: UUID           // 事务 ID
    let timestamp: Date               // 创建时间
    var entries: [FileOperation]      // 文件操作列表
}

struct FileOperation: Codable {
    let originalPath: URL             // 原始文件路径
    let backupPath: URL               // 备份文件路径
    let originalSize: Int64           // 原始大小
    let compressedSize: Int64         // 压缩后大小
    var rollbackStatus: RollbackStatus // 回滚状态
}
```

**何时修改**：
- 添加新的事务属性（如操作类型、用户备注）
- 修改持久化格式

**持久化位置**：
```
~/Library/Application Support/TinyAssets/transactions/
```

---

#### CompressionResult.swift
**用途**：压缩操作的返回结果

**关键内容**：
```swift
struct CompressionResult {
    let assetID: UUID                 // 资产 ID
    let success: Bool                 // 是否成功
    let originalSize: Int64           // 原始大小
    let compressedSize: Int64         // 压缩后大小
    let error: Error?                 // 错误信息
    let duration: TimeInterval        // 耗时
}
```

**何时修改**：
- 添加性能指标（如压缩速度）
- 添加质量指标（如 PSNR）

---

#### StatisticsData.swift
**用途**：统计面板数据

**关键内容**：
```swift
struct StatisticsData {
    var totalAssets: Int = 0          // 总资产数
    var selectedCount: Int = 0        // 已选数量
    var totalSize: Int64 = 0          // 总大小
    var selectedSize: Int64 = 0       // 已选大小
    var savedSize: Int64 = 0          // 节省空间
}
```

**何时修改**：
- 添加新的统计维度（如按文件类型统计）

---

### 2. 服务层 (Services/)

#### AssetScanner.swift
**用途**：高性能文件扫描，使用 AsyncStream 流式产生结果

**核心方法**：
```swift
func scanDirectory(_ rootURL: URL) -> AsyncStream<AssetItem>
func quickStatistics(_ rootURL: URL) async throws -> (count: Int, totalSize: Int64)
func cancelScan()
```

**工作流程**：
1. 接收根目录 URL
2. 异步递归遍历目录
3. 应用目录过滤规则（跳过 .git、Pods 等）
4. 筛选图像文件（.png、.jpg、.heic）
5. 获取文件元数据（大小）
6. 通过 AsyncStream 流式产生 AssetItem

**性能关键点**：
- ✅ 异步 I/O（不阻塞主线程）
- ✅ 目录提前过滤（减少 90% 无效遍历）
- ✅ 批量获取元数据（减少系统调用）

**何时修改**：
- 添加新的文件类型支持
- 优化过滤规则
- 添加文件内容分析（如图像尺寸）

---

#### CompressionEngine.swift
**用途**：并发压缩引擎，协调 PNG/JPEG 压缩

**核心方法**：
```swift
func compressAssets(
    _ assets: [AssetItem],
    progressHandler: @escaping (UUID, Double, Int64) -> Void
) async throws -> [CompressionResult]
```

**工作流程**：
1. 创建 TaskGroup
2. 限制并发数（CPU 核心数 - 1）
3. 根据文件类型调用对应的包装器
4. 收集压缩结果
5. 通过回调报告进度

**并发策略**：
```swift
let maxConcurrentTasks = ProcessInfo.processInfo.activeProcessorCount - 1

await withTaskGroup(of: CompressionResult.self) { group in
    var activeTasks = 0
    for asset in assets {
        if activeTasks >= maxConcurrentTasks {
            _ = await group.next()
            activeTasks -= 1
        }
        group.addTask { await self.compressAsset(asset) }
        activeTasks += 1
    }
}
```

**何时修改**：
- 添加新的压缩格式（如 WebP）
- 优化并发策略
- 添加压缩质量预测

---

#### TransactionManager.swift
**用途**：管理事务日志和文件回滚

**核心方法**：
```swift
func beginTransaction() -> UUID
func recordOperation(transactionID: UUID, operation: FileOperation)
func commitTransaction(transactionID: UUID)
func revertTransaction(transactionID: UUID, operationIDs: [UUID]?)
func listTransactions() -> [TransactionLog]
func cleanExpiredBackups(olderThan days: Int)
```

**原子性操作流程**：
```swift
// 1. 备份原始文件
try fileManager.copyItem(at: originalURL, to: backupURL)

// 2. 原子性替换
try fileManager.replaceItemAt(
    originalURL,
    withItemAt: compressedURL,
    backupItemName: nil,
    options: .usingNewMetadataOnly
)

// 3. 记录事务
recordOperation(transactionID, operation)

// 4. 持久化日志
try saveTransactionLog(transaction)
```

**何时修改**：
- 修改备份策略（如增量备份）
- 优化存储格式（如使用数据库）
- 添加事务合并功能

---

#### PNGQuantWrapper.swift & MozJPEGWrapper.swift
**用途**：封装外部压缩工具

**核心方法**：
```swift
func compress(inputURL: URL, outputURL: URL) async throws -> CompressionResult
```

**执行流程**：
1. 查找可执行文件路径
2. 构建命令行参数
3. 使用 Process API 异步执行
4. 捕获标准输出/错误
5. 解析压缩结果
6. 返回 CompressionResult

**参数配置**：
```swift
// PNGQuant
let arguments = [
    "--quality=65-85",
    "--skip-if-larger",
    "--force",
    "--ext", ".png",
    inputURL.path
]

// MozJPEG
let arguments = [
    "-quality", "80",
    "-progressive",
    "-optimize",
    "-outfile", outputURL.path,
    inputURL.path
]
```

**何时修改**：
- 调整压缩质量参数
- 添加自适应质量选择
- 集成其他压缩工具

---

#### QuickLookManager.swift
**用途**：集成 macOS Quick Look 快速预览

**核心方法**：
```swift
func previewFiles(_ urls: [URL], from view: NSView)
```

**何时修改**：
- 添加自定义预览样式
- 集成其他预览工具

---

### 3. 视图模型层 (ViewModels/)

#### AssetViewModel.swift
**用途**：管理资产列表、扫描、选择等核心逻辑

**关键属性**：
```swift
@Published var assets: [AssetItem] = []
@Published var isScanning: Bool = false
@Published var statistics: StatisticsData = StatisticsData()
@Published var errorMessage: String?
```

**核心方法**：
```swift
func scanDirectory(_ url: URL)
func selectAll()
func deselectAll()
func invertSelection()
func selectBySize(minimumMB: Double)
```

**扫描流程实现**：
```swift
func scanDirectory(_ url: URL) {
    isScanning = true
    assets.removeAll()
    
    Task { @MainActor in
        for await asset in scanner.scanDirectory(url) {
            assets.append(asset)
            updateStatistics()
        }
        isScanning = false
    }
}
```

**何时修改**：
- 添加新的选择逻辑
- 添加排序/过滤功能
- 集成搜索功能

---

#### CompressionViewModel.swift
**用途**：管理压缩操作和事务历史

**关键属性**：
```swift
@Published var isCompressing: Bool = false
@Published var compressionProgress: Double = 0.0
@Published var transactions: [TransactionLog] = []
```

**核心方法**：
```swift
func compressAssets(_ assets: [AssetItem])
func revertTransaction(_ transactionID: UUID, operationIDs: [UUID]?)
func confirmTransaction(_ transactionID: UUID)
func loadTransactions()
```

**何时修改**：
- 添加批量回滚
- 添加事务导出功能
- 添加压缩预览

---

### 4. 视图层 (Views/)

#### ContentView.swift
**用途**：主视图，SwiftUI 应用外壳

**组成部分**：
```swift
struct ContentView: View {
    var body: some View {
        VStack {
            ToolbarView()           // 工具栏
            StatisticsPanel()       // 统计面板
            AssetGridView()         // 网格视图（AppKit）
        }
    }
}
```

**何时修改**：
- 调整布局
- 添加新的 UI 组件
- 修改主题样式

---

#### AssetGridView.swift
**用途**：高性能网格视图，AppKit NSCollectionView 桥接

**核心组件**：
```swift
struct AssetGridView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSScrollView
    func updateNSView(_ nsView: NSScrollView, context: Context)
}

class AssetCollectionView: NSCollectionView { }

class AssetCell: NSCollectionViewItem {
    @IBOutlet weak var thumbnailImageView: NSImageView!
    @IBOutlet weak var checkboxButton: NSButton!
}
```

**性能优化点**：
- ✅ 单元格复用（prepareForReuse）
- ✅ 异步缩略图加载
- ✅ 后台线程图像解码
- ✅ 缩略图尺寸限制（256x256）

**何时修改**：
- 调整网格布局
- 优化缩略图加载策略
- 添加新的单元格样式

---

#### TransactionHistoryView.swift
**用途**：事务历史和回滚管理界面

**核心功能**：
- 显示事务列表
- 显示单个事务详情
- 支持完全/部分回滚
- 确认应用更改

**何时修改**：
- 优化 UI 交互
- 添加事务搜索
- 添加事务统计图表

---

### 5. 应用入口

#### TinyAssetsApp.swift
**用途**：应用生命周期管理

**关键内容**：
```swift
@main
struct TinyAssetsApp: App {
    @StateObject private var assetViewModel = AssetViewModel()
    @StateObject private var compressionViewModel = CompressionViewModel()
    
    var body: some Scene {
        WindowGroup {
            ContentView(
                assetViewModel: assetViewModel,
                compressionViewModel: compressionViewModel
            )
        }
        .commands {
            // 菜单栏命令
        }
    }
    
    init() {
        // 启动时清理过期备份
        TransactionManager.shared.cleanExpiredBackups(olderThan: 7)
    }
}
```

**何时修改**：
- 添加新的菜单命令
- 修改启动逻辑
- 集成应用设置

---

## 文件修改优先级

### P0 - 核心功能（慎重修改）
- ✅ AssetItem.swift - 核心数据结构
- ✅ AssetScanner.swift - 扫描引擎
- ✅ CompressionEngine.swift - 压缩引擎
- ✅ TransactionManager.swift - 事务管理

### P1 - 业务逻辑（常规修改）
- AssetViewModel.swift - 资产逻辑
- CompressionViewModel.swift - 压缩逻辑
- PNGQuantWrapper.swift - PNG 压缩
- MozJPEGWrapper.swift - JPEG 压缩

### P2 - UI 层（频繁修改）
- ContentView.swift - 主视图
- AssetGridView.swift - 网格视图
- TransactionHistoryView.swift - 历史视图

---

## 文件依赖关系图

```
TinyAssetsApp.swift
    ↓
ContentView.swift
    ↓
┌───────────────┬────────────────┐
↓               ↓                ↓
AssetViewModel  CompressionViewModel  AssetGridView
    ↓               ↓                ↓
AssetScanner    CompressionEngine   AssetCell
    ↓               ↓
    └───────────────┘
            ↓
    TransactionManager
            ↓
    TransactionLog
```

---

## 添加新功能的指引

### 1. 添加新的文件类型支持

**修改文件**：
1. `AssetScanner.swift` - 添加扩展名到 `imageExtensions`
2. `CompressionEngine.swift` - 添加新的压缩逻辑
3. 创建新的 `XxxWrapper.swift` - 封装压缩工具

### 2. 添加新的统计维度

**修改文件**：
1. `StatisticsData.swift` - 添加新属性
2. `AssetViewModel.swift` - 更新计算逻辑
3. `ContentView.swift` - 更新 UI 显示

### 3. 添加新的 UI 功能

**修改文件**：
1. `ContentView.swift` - 添加 UI 组件
2. `AssetViewModel.swift` - 添加业务逻辑
3. `.cursorrules` - 更新 UI 规范

---

## 文件命名规范

### Swift 文件
- **模型**：`XxxItem.swift`、`XxxData.swift`
- **服务**：`XxxService.swift`、`XxxManager.swift`、`XxxWrapper.swift`
- **视图模型**：`XxxViewModel.swift`
- **视图**：`XxxView.swift`

### 文档文件
- **指引**：`xxx-guide.md`
- **规范**：`xxx-spec.md`
- **总结**：`xxx-summary.md`

---

## 快速定位指引

| 需求 | 文件位置 |
|------|---------|
| 修改扫描逻辑 | `Services/AssetScanner.swift` |
| 修改压缩参数 | `Services/PNGQuantWrapper.swift` 或 `MozJPEGWrapper.swift` |
| 修改数据模型 | `Models/AssetItem.swift` |
| 修改 UI 布局 | `Views/ContentView.swift` |
| 修改网格性能 | `Views/AssetGridView.swift` |
| 修改事务逻辑 | `Services/TransactionManager.swift` |
| 修改回滚界面 | `Views/TransactionHistoryView.swift` |
| 添加菜单命令 | `TinyAssetsApp.swift` |

---

## 参考文档

- [architecture-guide.md](./architecture-guide.md) - 架构设计
- [code-guide.md](./code-guide.md) - 代码规范和示例
- [workflow-guide.md](./workflow-guide.md) - 功能流程
- [../technical-spec.md](../technical-spec.md) - 技术规范

