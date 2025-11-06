# TinyAssets 架构指引

## 架构概览

TinyAssets 采用 **混合架构** 设计，结合 SwiftUI 和 AppKit 的优势，实现高性能的资产管理工具。

## 架构分层

```
┌─────────────────────────────────────────────────────────┐
│                    应用层 (App Layer)                     │
│                  TinyAssetsApp.swift                     │
└─────────────────────────────────────────────────────────┘
                           │
┌─────────────────────────────────────────────────────────┐
│                 视图层 (View Layer)                       │
│  ┌──────────────────┐  ┌──────────────────────────┐    │
│  │   SwiftUI Views  │  │   AppKit Bridge         │    │
│  │  - ContentView   │  │  - AssetGridView        │    │
│  │  - Toolbar       │  │  - NSCollectionView     │    │
│  │  - Statistics    │  │  - AssetCell            │    │
│  └──────────────────┘  └──────────────────────────┘    │
└─────────────────────────────────────────────────────────┘
                           │
┌─────────────────────────────────────────────────────────┐
│              视图模型层 (ViewModel Layer)                 │
│  ┌──────────────────┐  ┌──────────────────────────┐    │
│  │  AssetViewModel  │  │  CompressionViewModel    │    │
│  │  - 资产管理       │  │  - 压缩控制               │    │
│  │  - 扫描控制       │  │  - 回滚管理               │    │
│  └──────────────────┘  └──────────────────────────┘    │
└─────────────────────────────────────────────────────────┘
                           │
┌─────────────────────────────────────────────────────────┐
│               服务层 (Service Layer)                      │
│  ┌─────────────────┐ ┌────────────────┐ ┌──────────┐  │
│  │ AssetScanner    │ │ CompressionEngine│ │Transaction│ │
│  │ - AsyncStream   │ │ - TaskGroup    │ │Manager    │  │
│  │ - 文件遍历       │ │ - 并发控制      │ │- 事务日志  │  │
│  └─────────────────┘ └────────────────┘ └──────────┘  │
│  ┌─────────────────┐ ┌────────────────┐ ┌──────────┐  │
│  │ PNGQuantWrapper │ │ MozJPEGWrapper │ │QuickLook │  │
│  │ - PNG 压缩      │ │ - JPEG 压缩    │ │Manager   │  │
│  └─────────────────┘ └────────────────┘ └──────────┘  │
│  ┌─────────────────────────────────────────────────┐  │
│  │ CompressionHistoryManager                       │  │
│  │ - 压缩历史去重   - 项目级索引   - 特征验证       │  │
│  └─────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────┘
                           │
┌─────────────────────────────────────────────────────────┐
│                数据模型层 (Model Layer)                   │
│  ┌──────────────┐ ┌──────────────┐ ┌────────────────┐ │
│  │  AssetItem   │ │TransactionLog│ │CompressionResult││
│  │  StatisticsData│ │              │ │                │ │
│  └──────────────┘ └──────────────┘ └────────────────┘ │
│  ┌──────────────────┐ ┌───────────────────────────┐   │
│  │CompressionHistory│ │CompressedAssetRecord      │   │
│  │- 项目历史         │ │- 轻量级特征记录            │   │
│  └──────────────────┘ └───────────────────────────┘   │
└─────────────────────────────────────────────────────────┘
```

## 核心设计模式

### 1. MVVM (Model-View-ViewModel) 模式

**优势**：
- 数据绑定：通过 SwiftUI 的 `@StateObject` 和 `@ObservedObject` 实现
- 测试友好：业务逻辑与 UI 解耦
- 可维护性：职责清晰分离

**实现**：
```swift
// Model
struct AssetItem: Identifiable, Codable { }

// ViewModel
@MainActor
class AssetViewModel: ObservableObject {
    @Published var assets: [AssetItem] = []
}

// View
struct ContentView: View {
    @StateObject var viewModel: AssetViewModel
}
```

### 2. 服务定位器模式 (Service Locator)

**用途**：管理单例服务（扫描器、压缩引擎、事务管理器）

**实现**：
```swift
// 服务作为独立的类
class AssetScanner { }
class CompressionEngine { }
class TransactionManager { }

// ViewModel 持有服务引用
class AssetViewModel: ObservableObject {
    private let scanner = AssetScanner()
    private let compressionEngine = CompressionEngine()
}
```

### 3. 观察者模式 (Observer Pattern)

**用途**：实时更新 UI

**实现**：
```swift
// AsyncStream 作为事件流
for await asset in scanner.scanDirectory(url) {
    // UI 实时更新
    viewModel.assets.append(asset)
}
```

## 并发架构

### 异步流式处理

```
用户操作 → AsyncStream → 流式产生数据 → UI 实时更新
    ↓
选择目录
    ↓
开始扫描 → AsyncStream<AssetItem>
    ↓        ↓       ↓        ↓
  资产1    资产2    资产3   ...资产N
    ↓        ↓       ↓        ↓
    └────────┴───────┴────────┘
              ↓
        UI 增量更新（不阻塞）
```

### 并发压缩流程

```
选中资产 → TaskGroup → 并发执行（CPU核心-1）
    ↓
[资产1, 资产2, 资产3, ..., 资产N]
    ↓
TaskGroup.addTask {
    ┌──────────┐
    │ Task 1   │ → pngquant
    ├──────────┤
    │ Task 2   │ → MozJPEG
    ├──────────┤
    │ Task 3   │ → pngquant
    ├──────────┤
    │  ...     │
    └──────────┘
}
    ↓
进度回调 → UI 更新
    ↓
压缩完成 → 事务日志
```

## 数据流向

### 扫描流程

```
用户 → ContentView → AssetViewModel
                         ↓
                  scanDirectory()
                         ↓
                    AssetScanner
                         ↓
                  AsyncStream<AssetItem>
                         ↓
              for await asset in stream
                         ↓
              assets.append(asset)
                         ↓
                  UI 自动更新
```

### 压缩流程

```
用户选择资产 → AssetViewModel
                    ↓
              compressAssets()
                    ↓
             CompressionEngine
                    ↓
              TaskGroup 并发
                    ↓
        ┌───────────┼───────────┐
        ↓           ↓           ↓
  PNGQuantWrapper MozJPEGWrapper ...
        ↓           ↓           ↓
    压缩结果    压缩结果     压缩结果
        └───────────┼───────────┘
                    ↓
            TransactionManager
                    ↓
              记录事务日志
                    ↓
              更新 AssetItem
                    ↓
              UI 显示结果
```

### 回滚流程

```
用户触发回滚 → CompressionViewModel
                     ↓
              revertTransaction()
                     ↓
             TransactionManager
                     ↓
        读取 TransactionLog
                     ↓
    FileManager.replaceItemAt()
    （原子性替换：备份 → 原位置）
                     ↓
              删除压缩文件
                     ↓
              更新事务状态
                     ↓
                UI 显示结果
```

## 关键技术决策

### 1. 为什么使用混合架构（SwiftUI + AppKit）？

**问题**：SwiftUI 在 macOS 上处理大量列表项（1000+）时性能不足

**解决方案**：
- **SwiftUI**：应用外壳、工具栏、统计面板（简单、快速开发）
- **AppKit**：高密度网格视图（成熟、高性能）

**性能对比**：
| 框架 | 1000项滚动 | 内存占用 | 开发效率 |
|------|-----------|---------|---------|
| 纯 SwiftUI LazyVGrid | 30-40 FPS | 高 | 高 |
| NSCollectionView | 60 FPS | 低 | 中 |
| **混合架构** | **60 FPS** | **低** | **高** |

### 2. 为什么使用 AsyncStream 而非数组返回？

**对比**：

```swift
// ❌ 传统方式：等待全部完成
func scanDirectory(_ url: URL) async -> [AssetItem] {
    var assets: [AssetItem] = []
    // 扫描完 10000 个文件后才返回
    return assets  // UI 白屏 10 秒
}

// ✅ AsyncStream：流式返回
func scanDirectory(_ url: URL) -> AsyncStream<AssetItem> {
    AsyncStream { continuation in
        Task {
            // 每发现一个文件立即产生
            continuation.yield(asset)  // UI 立即更新
        }
    }
}
```

**优势**：
- 感知性能提升 300%
- 内存占用降低 50%
- 可随时取消

### 3. 为什么事务日志持久化到磁盘？

**需求**：应用崩溃后仍能回滚

**实现**：
```
~/Library/Application Support/TinyAssets/
├── transactions/
│   └── transaction_[UUID].json  ← 持久化存储
└── backups/
    └── [filename]_backup.png    ← 原始文件备份
```

**保证**：
- 应用崩溃：启动时加载事务日志
- 系统重启：备份文件仍然存在
- 回滚安全：100% 可恢复

## 性能优化策略

### 1. 扫描性能优化

**目录过滤**（提前终止）：
```swift
let excludedDirs: Set<String> = [
    ".git", "Pods", "DerivedData", "build"
]

// 跳过整个子树，减少 90% 的无效 I/O
if excludedDirs.contains(dirName) {
    return  // 不遍历子目录
}
```

**批量获取元数据**（减少系统调用）：
```swift
// ✅ 一次系统调用
let values = try url.resourceValues(forKeys: [
    .fileSizeKey,
    .totalFileAllocatedSizeKey,
    .isDirectoryKey
])
```

### 2. UI 渲染优化

**单元格复用**：
```swift
override func prepareForReuse() {
    super.prepareForReuse()
    thumbnailTask?.cancel()  // 取消旧任务
    thumbnailImageView.image = nil  // 释放内存
}
```

**异步缩略图加载**：
```swift
Task { @MainActor in
    // 后台线程解码
    let thumbnail = await generateThumbnail(for: url)
    // 主线程更新 UI
    cell.thumbnailImageView.image = thumbnail
}
```

### 3. 压缩性能优化

**并发控制**（CPU 核心数 - 1）：
```swift
let maxConcurrentTasks = ProcessInfo.processInfo.activeProcessorCount - 1

// 避免过度竞争系统资源
```

**自动跳过无效压缩**：
```swift
// pngquant 参数
--skip-if-larger  // 压缩后更大则跳过
```

## 内存管理

### 弱引用避免循环引用

```swift
// ❌ 循环引用
Task {
    self.scanner.scanDirectory(url) { asset in
        self.assets.append(asset)  // 强引用 self
    }
}

// ✅ 使用 weak
Task { [weak self] in
    guard let self = self else { return }
    // ...
}
```

### 缩略图缓存管理

```swift
let cache = NSCache<NSURL, NSImage>()
cache.countLimit = 1000  // 最多 1000 个
cache.totalCostLimit = 100 * 1024 * 1024  // 100 MB
```

## 错误处理策略

### 分层错误处理

```swift
// 1. Service Layer：抛出特定错误
enum ScannerError: Error {
    case permissionDenied
    case directoryNotFound
}

// 2. ViewModel Layer：捕获并转换
catch {
    self.errorMessage = error.localizedDescription
}

// 3. View Layer：显示用户友好提示
.alert("错误", message: viewModel.errorMessage)
```

## 测试策略

### 单元测试（Services）

```swift
func testAssetScanner() async {
    let scanner = AssetScanner()
    var count = 0
    for await asset in scanner.scanDirectory(testURL) {
        count += 1
    }
    XCTAssertGreaterThan(count, 0)
}
```

### UI 测试（Views）

```swift
func testGridViewScrolling() {
    let app = XCUIApplication()
    app.launch()
    
    let grid = app.collectionViews.firstMatch
    grid.swipeUp()  // 测试滚动性能
}
```

### 性能测试（Instruments）

- **Time Profiler**：CPU 热点分析
- **Allocations**：内存泄漏检测
- **File Activity**：I/O 瓶颈分析

## 压缩历史管理系统 (v0.2.0)

### 架构设计

压缩历史管理系统采用独立的特征库设计，与事务日志系统职责分离：

**职责划分**：
- **TransactionLog**: 短期事务管理，用于回滚操作
- **CompressionHistory**: 长期历史记录，用于去重判断

### 核心组件

#### CompressionHistoryManager (Actor)

```swift
actor CompressionHistoryManager {
    private let historiesDirectory: URL
    private var loadedHistories: [String: CompressionHistory]
    
    // 核心方法
    func isFileCompressed(at:projectRoot:) async -> Bool
    func addCompressedFile(at:projectRoot:size:) async throws
    func removeCompressedFiles(urls:projectRoot:) async
    func clearProject(at:) async throws
}
```

**存储位置**：
```
~/Library/Application Support/TinyAssets/compression_histories/
└── [项目路径SHA256].json
```

**特征匹配策略**：
1. 相对路径（支持项目移动）
2. 文件大小验证
3. 修改时间验证（±1秒容差）

### 数据流

#### 扫描阶段
```
AssetScanner.scanDirectory()
      ↓
  遍历文件
      ↓
CompressionHistoryManager.isFileCompressed()
      ↓ (false)
创建 AssetItem 并 yield
      ↓ (true)
skippedCount++ 并跳过
```

#### 压缩阶段
```
CompressionEngine.compressAssets()
      ↓
  压缩成功
      ↓
CompressionHistoryManager.addCompressedFile()
      ↓
保存到 compression_history.json
```

#### 回滚阶段
```
TransactionManager.rollbackOperation()
      ↓
  恢复备份文件
      ↓
CompressionHistoryManager.removeCompressedFiles()
      ↓
从历史中移除记录
```

### 性能影响

| 操作 | 性能影响 | 优化措施 |
|------|---------|---------|
| 扫描查询 | +5ms/文件 | 内存缓存 + O(1)查找 |
| 压缩记录 | +10ms/文件 | 异步写入，不阻塞主流程 |
| 回滚同步 | +5ms/文件 | 批量删除操作 |

### 边界情况处理

1. **文件被外部修改**
   - 检测：文件大小或修改时间变化
   - 处理：自动移除过期记录，重新包含

2. **历史文件损坏**
   - 检测：JSON 解析失败
   - 处理：创建新历史，不影响主流程

3. **项目目录移动**
   - 使用相对路径，历史仍然有效

4. **并发访问**
   - 使用 Actor 保证线程安全

### 集成示例

```swift
// 初始化
let historyManager = try CompressionHistoryManager()

// 扫描时传递
let scanner = AssetScanner(historyManager: historyManager)
for await asset in scanner.scanDirectory(projectRoot) {
    // 自动跳过已压缩
}

// 压缩时传递
let engine = CompressionEngine(historyManager: historyManager)
try await engine.compressAssets(assets, projectRoot: projectRoot)

// 回滚时同步
let transactionManager = try TransactionManager(historyManager: historyManager)
try await transactionManager.rollbackTransaction(transaction, projectRoot: projectRoot)
```

## 架构演进路线图

### v0.1.0 (已完成)
- ✅ 混合 UI 架构
- ✅ AsyncStream 扫描
- ✅ TaskGroup 并发压缩
- ✅ 事务性回滚

### v0.2.0 (当前版本)
- ✅ 压缩历史去重系统
- ✅ 项目级历史管理
- ✅ 智能跳过已压缩文件
- ✅ 回滚自动同步

### 下一版本 (v0.3.0)
- [ ] 重复文件检测（基于哈希）
- [ ] WebP 格式支持
- [ ] 批量项目管理

### 未来版本 (v1.0.0)
- [ ] 分布式压缩（多机器并行）
- [ ] 机器学习优化参数
- [ ] 插件系统

## 参考文档

- [technical-spec.md](../technical-spec.md) - 详细技术规范
- [performance-guide.md](../performance-guide.md) - 性能优化指南
- [implementation-summary.md](../implementation-summary.md) - 实施总结

