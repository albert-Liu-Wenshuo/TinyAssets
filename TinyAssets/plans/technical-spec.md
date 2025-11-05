# Project Hydra - 技术规范文档

## 项目概述

**项目名称**：TinyAssets (Project Hydra)  
**目标**：高性能 Xcode 资产优化工具  
**平台**：macOS 12.0+  
**语言**：Swift 5.10+

## 四大核心目标与性能基准

### 目标 1：非阻塞 I/O
**要求**：针对包含数万文件的项目进行文件扫描时，必须确保 I/O 操作不会阻塞主线程。

**性能基准**：
- 扫描 10,000 个文件 < 5 秒
- 扫描 100,000 个文件 < 30 秒
- UI 保持完全响应（主线程无阻塞）

**技术实现**：
- `AsyncStream` 流式产生扫描结果
- `URLResourceKey` 高效获取文件元数据
- 异步递归目录遍历

### 目标 2：高密度 UI 响应性
**要求**：可视化网格必须支持对数千个资产进行流畅的滚动和快速图像加载。

**性能基准**：
- 网格滚动保持 60 FPS
- 加载 1,000+ 缩略图无 UI 卡顿
- 内存占用 < 500 MB（处理万级资产时）

**技术实现**：
- AppKit `NSCollectionView`（高效单元格复用）
- 异步缩略图生成（后台线程 + CGImageSource）
- 懒加载 + 内存缓存管理

### 目标 3：最大压缩效率
**要求**：压缩流程必须执行行业领先的体积优化，同时遵循高保真的质量标准。

**性能基准**：
- PNG 压缩率 > 50%（质量 65-85）
- JPEG 压缩率 > 30%（质量 80，渐进式）
- 压缩速度：单核心 ~2 MB/s

**技术实现**：
- pngquant（PNG 有损压缩）
- MozJPEG（JPEG 高保真压缩）
- TaskGroup 并发控制（CPU 核心数 - 1）

### 目标 4：保证事务安全性
**要求**：所有文件修改必须是原子性操作，并通过定制的回滚机制实现完全可逆性。

**性能基准**：
- 100% 原子性文件替换
- 支持部分/全部批处理回滚
- 跨会话持久化事务日志

**技术实现**：
- `FileManager.replaceItemAt` 原子替换
- JSON 持久化事务日志
- 备份文件管理（7 天保留期）

---

## 技术栈详细说明

### 并发模型
**核心技术**：Swift Structured Concurrency (async/await)

```swift
// 扫描器主函数签名
func scanDirectory(_ rootURL: URL) -> AsyncStream<AssetItem>

// 压缩器主函数签名
func compressAssets(_ assets: [AssetItem]) async throws -> [CompressionResult]
```

**优势**：
- 编译时检查数据竞争
- 取消传播机制
- 结构化生命周期管理

### 文件系统 API
**核心技术**：URLResourceKey + FileManager

```swift
// 获取文件元数据（单次系统调用）
let keys: Set<URLResourceKey> = [
    .fileSizeKey,              // 逻辑大小
    .totalFileAllocatedSizeKey, // 物理分配大小（更准确）
    .isDirectoryKey,
    .nameKey
]

let resourceValues = try url.resourceValues(forKeys: keys)
```

**为什么选择 allocatedSize**：
- APFS/HFS+ 物理块分配
- 反映真实磁盘占用
- 识别碎片化资产

### UI 框架（混合架构）

#### SwiftUI 层
**负责**：
- 应用程序外壳（Window、Navigation）
- 工具栏和控制按钮
- 统计面板（实时数据绑定）

```swift
struct ContentView: View {
    @StateObject var viewModel: AssetViewModel
    
    var body: some View {
        VStack {
            ToolbarView(viewModel: viewModel)
            StatisticsPanel(stats: viewModel.statistics)
            AssetGridView(assets: viewModel.assets) // AppKit 桥接
        }
    }
}
```

#### AppKit 层
**负责**：
- 高密度图像网格（NSCollectionView）
- 高性能滚动和单元格复用
- 精细内存管理

```swift
class AssetCollectionView: NSCollectionView {
    // 单元格复用标识符
    private let itemIdentifier = NSUserInterfaceItemIdentifier("AssetCell")
    
    override func awakeFromNib() {
        super.awakeFromNib()
        register(AssetCell.self, forItemWithIdentifier: itemIdentifier)
    }
}
```

**为什么不用纯 SwiftUI**：
- macOS LazyVGrid 在 1000+ 项时性能下降
- NSCollectionView 提供更细粒度的控制
- 成熟的内存管理和布局失效机制

### 压缩引擎

#### pngquant（PNG 优化）
**版本**：2.18.0+  
**编译选项**：静态链接，包含 libimagequant

**命令行参数**：
```bash
pngquant --quality=65-85 \
         --skip-if-larger \
         --force \
         --ext .png \
         --verbose \
         [input_file]
```

**输出解析**：
```
Input: 1024KB, Output: 512KB, Saved: 50.0%
```

#### MozJPEG（JPEG 优化）
**版本**：4.1.1+  
**优势**：渐进式 JPEG 优化，低文件大小高质量

**命令行参数**：
```bash
cjpeg -quality 80 \
      -progressive \
      -optimize \
      -outfile [output_file] \
      [input_file]
```

**性能对比**：
| 工具 | 质量 | 速度 | 压缩率 |
|------|------|------|--------|
| pngquant | 高 | 快 | 50-70% |
| MozJPEG | 高 | 中 | 30-50% |
| 系统 libpng | 中 | 快 | 10-20% |

---

## 数据模型定义

### AssetItem（核心资产模型）
```swift
struct AssetItem: Identifiable, Codable, Hashable {
    let id: UUID
    let url: URL
    let logicalSize: Int64        // fileSize
    let allocatedSize: Int64      // totalFileAllocatedSize
    var fileSizeDelta: Int64 = 0  // 压缩后节省的字节数
    var isSelected: Bool = false
    var status: AssetStatus = .indexed
    
    // 计算属性
    var compressionRatio: Double {
        guard fileSizeDelta > 0 else { return 0 }
        return Double(fileSizeDelta) / Double(allocatedSize) * 100.0
    }
}

enum AssetStatus: String, Codable {
    case indexed      // 已扫描到
    case selected     // 用户已选择
    case compressing  // 正在压缩
    case completed    // 压缩完成
    case failed       // 压缩失败
    case reverted     // 已回滚
}
```

### TransactionLog（事务日志）
```swift
struct TransactionLog: Codable {
    let transactionID: UUID
    let timestamp: Date
    var entries: [FileOperation]
    
    // 计算属性
    var totalSavings: Int64 {
        entries.reduce(0) { $0 + ($1.originalSize - $1.compressedSize) }
    }
}

struct FileOperation: Codable, Identifiable {
    let id: UUID
    let originalPath: URL
    let backupPath: URL
    let originalSize: Int64
    let compressedSize: Int64
    var rollbackStatus: RollbackStatus
    let timestamp: Date
}

enum RollbackStatus: String, Codable {
    case pending   // 等待用户确认
    case applied   // 已应用（替换完成）
    case reverted  // 已回滚
}
```

### CompressionResult（压缩结果）
```swift
struct CompressionResult {
    let assetID: UUID
    let success: Bool
    let originalSize: Int64
    let compressedSize: Int64
    let error: Error?
    let duration: TimeInterval
    
    var savedBytes: Int64 {
        originalSize - compressedSize
    }
}
```

---

## 关键架构决策的理由

### 1. 为什么使用 AsyncStream 而非传统数组？
**问题**：扫描大型项目时，等待所有文件路径加载完成会导致长时间"白屏"。

**解决方案**：
```swift
func scanDirectory(_ url: URL) -> AsyncStream<AssetItem> {
    AsyncStream { continuation in
        Task {
            await recursiveScan(url: url, continuation: continuation)
            continuation.finish()
        }
    }
}

// UI 层消费
for await asset in scanner.scanDirectory(projectURL) {
    assets.append(asset)  // UI 立即更新
}
```

**优势**：
- 流式 UI 更新（感知性能提升 300%）
- 内存占用降低（不需要缓存全部路径）
- 可以提前终止扫描

### 2. 为什么优先报告 allocatedSize？
**技术原因**：
```swift
// 逻辑大小：文件本身字节数
let logicalSize = resourceValues.fileSize  // 1024 bytes

// 物理分配大小：磁盘上实际占用空间
let allocatedSize = resourceValues.totalFileAllocatedSize  // 4096 bytes (1 block)
```

**在 APFS 上**：
- 小文件会占用整个块（通常 4 KB）
- allocatedSize 更准确反映磁盘占用
- 对于 Xcode 项目优化更有意义

### 3. 为什么不修改 .xcassets？
**技术限制**：
```json
// .xcassets/Image.imageset/Contents.json
{
  "images" : [
    {
      "filename" : "image.png",
      "idiom" : "universal",
      "scale" : "1x"
    }
  ],
  "info" : {
    "version" : 1,
    "author" : "xcode"
  }
}
```

**风险**：
- Xcode 内部完整性检查会失败
- 破坏 App Thinning 和 Slicing
- 违反 Asset Catalog 的设计原则

**替代方案**：
- 仅优化松散资源文件
- UI 提示引导用户使用 Xcode 内置优化

---

## 事务日志格式规范

### 持久化格式（JSON）
```json
{
  "transactionID": "550e8400-e29b-41d4-a716-446655440000",
  "timestamp": "2025-11-05T10:30:45Z",
  "entries": [
    {
      "id": "660e8400-e29b-41d4-a716-446655440001",
      "originalPath": "file:///Users/dev/Project/Assets/icon.png",
      "backupPath": "file:///Users/dev/Library/Application%20Support/TinyAssets/backups/icon_backup.png",
      "originalSize": 2048000,
      "compressedSize": 1024000,
      "rollbackStatus": "applied",
      "timestamp": "2025-11-05T10:30:50Z"
    }
  ]
}
```

### 存储位置
```
~/Library/Application Support/TinyAssets/
├── transactions/
│   ├── transaction_[UUID].json
│   └── transaction_[UUID].json
└── backups/
    ├── [original_filename]_[UUID]_backup.png
    └── [original_filename]_[UUID]_backup.jpg
```

### 清理策略
1. **立即清理**：用户点击"应用更改"后
2. **定期清理**：启动时删除 7 天前的备份
3. **手动清理**：提供"清理所有备份"菜单项

---

## 性能优化策略

### 扫描优化
```swift
// 目录过滤（减少 I/O）
let excludedDirs: Set<String> = [
    ".git", "Pods", "DerivedData", "build",
    ".build", "xcuserdata", "node_modules"
]

// 提前终止不相关路径
guard !excludedDirs.contains(dirName) else {
    return  // 跳过整个子树
}
```

### 图像加载优化
```swift
// CGImageSource 缩略图生成（比 NSImage resize 快 10x）
let options: [CFString: Any] = [
    kCGImageSourceCreateThumbnailWithTransform: true,
    kCGImageSourceCreateThumbnailFromImageAlways: true,
    kCGImageSourceThumbnailMaxPixelSize: 256
]
let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
```

### 压缩并发控制
```swift
let maxConcurrentTasks = ProcessInfo.processInfo.activeProcessorCount - 1

await withTaskGroup(of: CompressionResult.self) { group in
    var activeTasks = 0
    for asset in assets {
        if activeTasks >= maxConcurrentTasks {
            _ = await group.next()
            activeTasks -= 1
        }
        group.addTask {
            await compressAsset(asset)
        }
        activeTasks += 1
    }
}
```

---

## 测试与验证

### 单元测试覆盖
- [ ] AssetScanner 扫描准确性
- [ ] TransactionManager 原子性操作
- [ ] CompressionEngine 并发控制
- [ ] 回滚机制完整性

### 性能测试
- [ ] 扫描 10,000 文件 < 5 秒
- [ ] 网格滚动 60 FPS（Instruments 验证）
- [ ] 压缩吞吐量 > 2 MB/s/core

### 边界条件测试
- [ ] 空目录扫描
- [ ] 权限不足的文件
- [ ] 压缩失败回滚
- [ ] 应用程序崩溃恢复

---

## 未来扩展计划

### 阶段 2 功能
1. **重复文件检测**：基于内容哈希（MD5/SHA-256）
2. **WebP 转换**：支持现代图像格式
3. **批量重命名**：优化文件命名规范
4. **导出报告**：生成优化报告（PDF/CSV）

### 性能提升方向
1. **增量扫描**：仅扫描变更文件
2. **智能预测**：机器学习预测最佳压缩参数
3. **分布式压缩**：利用多台机器并行处理

---

## 参考文献

1. Apple Documentation: URLResourceKey
2. Apple Documentation: NSCollectionView
3. pngquant Official Documentation
4. MozJPEG GitHub Repository
5. Swift Concurrency Roadmap
6. APFS File System Documentation

