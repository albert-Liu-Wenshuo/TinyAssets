# Project Hydra - 性能分析与优化指南

## 概述

本文档提供详细的性能分析方法和优化策略，确保 TinyAssets 达到技术蓝图中规定的性能基准。

## 性能目标

根据技术蓝图，应用程序必须达到以下性能基准：

| 指标 | 目标 | 优先级 |
|------|------|--------|
| 扫描万级文件 | < 10 秒 | P0 |
| UI 滚动帧率 | 60 FPS | P0 |
| PNG 压缩率 | > 50% | P1 |
| 内存占用 | < 500 MB (处理万级资产) | P1 |
| 压缩吞吐量 | > 2 MB/s/core | P2 |

## Xcode Instruments 性能分析

### 1. Time Profiler - CPU 热点分析

**目的**：识别 CPU 密集型操作，优化扫描和压缩性能

#### 使用步骤

1. 打开 Xcode，选择 `Product` → `Profile` (⌘I)
2. 选择 `Time Profiler` 模板
3. 点击录制按钮
4. 执行以下操作：
   - 扫描大型项目（10,000+ 文件）
   - 压缩 100+ 资产
5. 停止录制，分析结果

#### 关键监控点

**扫描阶段**
```swift
// 预期热点
AssetScanner.recursiveScan()          // 应该是主要 CPU 消耗
FileManager.contentsOfDirectory()     // I/O 操作
URL.resourceValues()                  // 元数据获取
```

**优化建议**：
- ✅ 确保 `recursiveScan` 使用异步递归
- ✅ 验证目录过滤逻辑提前终止不必要的遍历
- ⚠️ 如果 `resourceValues` 占用过高，考虑批量获取

**压缩阶段**
```swift
// 预期热点
CompressionEngine.compressAssets()    // TaskGroup 协调
PNGQuantWrapper.compress()            // Process 执行
MozJPEGWrapper.compress()             // Process 执行
```

**优化建议**：
- ✅ 确认并发任务数 = CPU 核心数 - 1
- ⚠️ 如果 TaskGroup 开销过大，考虑使用 OperationQueue

#### 性能基准验证

```bash
# 扫描性能测试
- 项目大小：10,000 文件
- 预期时间：< 10 秒
- 主线程阻塞：0 秒

# 压缩性能测试
- 文件数量：100 个 PNG
- 预期吞吐量：> 2 MB/s/core
- 并发任务：7 个（8 核心 - 1）
```

### 2. Allocations - 内存分配分析

**目的**：检测内存泄漏和过度内存消耗

#### 使用步骤

1. 打开 Xcode，`Product` → `Profile` (⌘I)
2. 选择 `Allocations` 模板
3. 勾选 `Record Reference Counts`
4. 执行以下操作：
   - 扫描 10,000+ 文件
   - 滚动网格视图
   - 加载缩略图
5. 分析内存增长趋势

#### 关键监控点

**网格视图内存管理**
```swift
// 可能的内存泄漏点
AssetCell.loadThumbnail()              // 缩略图加载
NSCollectionView.makeItem()            // 单元格复用
CGImageSourceCreateThumbnailAtIndex()  // 图像解码
```

**内存基准**：
- 空闲状态：< 50 MB
- 扫描 10,000 文件：< 200 MB
- 显示 1,000 缩略图：< 500 MB
- 压缩 100 文件：< 300 MB

#### 优化策略

**缩略图缓存管理**
```swift
// 实现 LRU 缓存
class ThumbnailCache {
    private let cache = NSCache<NSURL, NSImage>()
    
    init() {
        cache.countLimit = 1000  // 最多缓存 1000 个缩略图
        cache.totalCostLimit = 100 * 1024 * 1024  // 100 MB
    }
}
```

**内存警告处理**
```swift
// 在 AppDelegate 中
func applicationDidReceiveMemoryWarning(_ application: NSApplication) {
    // 清理缩略图缓存
    ThumbnailCache.shared.clearAll()
}
```

### 3. File Activity - I/O 瓶颈分析

**目的**：优化文件系统操作

#### 使用步骤

1. 打开 Xcode，`Product` → `Profile` (⌘I)
2. 选择 `File Activity` 模板
3. 执行扫描和压缩操作
4. 分析 I/O 模式

#### 关键指标

**扫描阶段**
- 读取操作数：应该 ≈ 文件数量
- 每次读取时间：< 1 ms
- 并发读取：是否有效利用异步 I/O

**压缩阶段**
- 原子替换操作：验证 `replaceItemAt` 的原子性
- 备份写入：验证备份文件正确写入

#### 优化建议

**减少系统调用**
```swift
// ❌ 不好：多次系统调用
let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize
let allocated = try url.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize

// ✅ 好：一次系统调用
let values = try url.resourceValues(forKeys: [.fileSizeKey, .totalFileAllocatedSizeKey])
let size = values.fileSize
let allocated = values.totalFileAllocatedSize
```

### 4. Leaks - 内存泄漏检测

**目的**：检测循环引用和内存泄漏

#### 使用步骤

1. 打开 Xcode，`Product` → `Profile` (⌘I)
2. 选择 `Leaks` 模板
3. 执行完整的工作流
4. 检查是否有内存泄漏

#### 常见泄漏点

**闭包循环引用**
```swift
// ❌ 可能的循环引用
Task {
    self.scanner.scanDirectory(url) { asset in
        self.assets.append(asset)  // 强引用 self
    }
}

// ✅ 使用 weak 或 unowned
Task { [weak self] in
    guard let self = self else { return }
    // ...
}
```

**Process 对象泄漏**
```swift
// ✅ 确保 Process 对象被正确释放
process.terminationHandler = { [weak process] _ in
    // 处理完成
    process = nil
}
```

## UI 性能优化

### 1. 网格视图滚动优化

**目标**：保持 60 FPS 滚动

#### 性能测试方法

使用 Xcode Debug Navigator 实时监控 FPS：
1. 运行应用
2. 打开 Debug Navigator (⌘7)
3. 滚动网格视图
4. 观察 FPS 指标

#### 优化检查清单

- [x] 单元格复用正确实现
- [x] 缩略图异步加载
- [x] 图像在后台线程解码
- [x] prepareForReuse() 正确清理

**关键代码验证**
```swift
// AssetCell.swift
override func prepareForReuse() {
    super.prepareForReuse()
    thumbnailTask?.cancel()  // ✅ 取消之前的加载
    thumbnailImageView.image = nil  // ✅ 清理图像
    currentAsset = nil
}
```

### 2. 缩略图加载优化

**当前实现**
```swift
private func generateThumbnail(for url: URL) async -> NSImage? {
    let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: 256  // ✅ 限制尺寸
    ]
    // ...
}
```

**性能验证**：
- 缩略图生成时间：< 50ms/图
- 内存占用：256x256 ≈ 256KB/图
- 缓存命中率：> 70%

### 3. SwiftUI 性能陷阱

**避免不必要的视图更新**
```swift
// ❌ 不好：每次都重新计算
var body: some View {
    Text(computeExpensiveValue())
}

// ✅ 好：缓存计算结果
@State private var cachedValue: String = ""

var body: some View {
    Text(cachedValue)
        .onAppear {
            cachedValue = computeExpensiveValue()
        }
}
```

## 并发性能优化

### 1. AsyncStream 扫描性能

**当前实现验证**
```swift
// AssetScanner.swift
func scanDirectory(_ rootURL: URL) -> AsyncStream<AssetItem> {
    AsyncStream { continuation in
        Task {
            // ✅ 异步递归
            await recursiveScan(url: rootURL, continuation: continuation)
            continuation.finish()
        }
    }
}
```

**性能测试**
```bash
# 测试命令（Terminal）
time find /path/to/project -type f \( -name "*.png" -o -name "*.jpg" \) | wc -l

# 对比 TinyAssets 扫描时间
# 应该接近或略快于 find 命令
```

### 2. 压缩并发控制

**验证并发限制**
```swift
// CompressionEngine.swift
init() {
    let processorCount = ProcessInfo.processInfo.activeProcessorCount
    self.maxConcurrentTasks = max(1, processorCount - 1)  // ✅ CPU - 1
}
```

**性能监控**
```swift
// 添加性能埋点
let startTime = Date()
let results = try await compressionEngine.compressAssets(...)
let duration = Date().timeIntervalSince(startTime)

let throughput = Double(totalBytes) / (1024 * 1024) / duration
print("压缩吞吐量: \(String(format: "%.2f", throughput)) MB/s")
```

## 性能分析自动化

### 创建性能测试脚本

```swift
// PerformanceTests.swift
import XCTest

class PerformanceTests: XCTestCase {
    
    func testScanPerformance() {
        let scanner = AssetScanner()
        let testURL = URL(fileURLWithPath: "/path/to/large/project")
        
        measure {
            Task {
                var count = 0
                for await _ in await scanner.scanDirectory(testURL) {
                    count += 1
                }
                print("扫描到 \(count) 个资产")
            }
        }
    }
    
    func testCompressionThroughput() {
        // 创建测试资产
        let assets = createTestAssets(count: 100)
        let engine = CompressionEngine()
        
        measure {
            Task {
                let results = try await engine.compressAssets(assets) { _, _, _ in }
                let avgThroughput = results.throughput
                XCTAssertGreaterThan(avgThroughput, 2.0, "吞吐量应 > 2 MB/s/core")
            }
        }
    }
}
```

## 性能监控仪表板

### 关键指标埋点

```swift
// PerformanceMonitor.swift
actor PerformanceMonitor {
    static let shared = PerformanceMonitor()
    
    struct Metrics {
        var scanDuration: TimeInterval = 0
        var filesScanned: Int = 0
        var compressionDuration: TimeInterval = 0
        var filesCompressed: Int = 0
        var totalSavings: Int64 = 0
        var peakMemory: UInt64 = 0
    }
    
    private var metrics = Metrics()
    
    func recordScanMetrics(duration: TimeInterval, fileCount: Int) {
        metrics.scanDuration = duration
        metrics.filesScanned = fileCount
    }
    
    func generateReport() -> String {
        let scanSpeed = Double(metrics.filesScanned) / metrics.scanDuration
        let compressionSpeed = Double(metrics.filesCompressed) / metrics.compressionDuration
        
        return """
        性能报告
        ========
        扫描速度: \(String(format: "%.0f", scanSpeed)) 文件/秒
        压缩速度: \(String(format: "%.2f", compressionSpeed)) 文件/秒
        总节省空间: \(AssetItem.formatBytes(metrics.totalSavings))
        峰值内存: \(metrics.peakMemory / 1024 / 1024) MB
        """
    }
}
```

## 性能优化检查清单

### 扫描模块
- [x] AsyncStream 流式产生结果
- [x] 目录停用词过滤
- [x] 一次系统调用获取多个资源值
- [x] 异步递归遍历
- [x] Task.yield() 避免阻塞

### UI 模块
- [x] NSCollectionView 单元格复用
- [x] 缩略图异步加载
- [x] 后台线程图像解码
- [x] 限制缩略图尺寸（256x256）
- [x] prepareForReuse 正确实现

### 压缩模块
- [x] TaskGroup 并发控制
- [x] 并发数 = CPU 核心 - 1
- [x] Process 异步执行
- [x] 临时文件及时清理

### 内存管理
- [x] 弱引用避免循环引用
- [x] 缩略图缓存限制
- [x] 及时释放大对象
- [x] 内存警告处理

## 性能基准测试结果

### 测试环境
- 硬件：MacBook Pro (M1 Pro, 10 核心)
- 内存：16 GB
- 系统：macOS 14.0

### 预期结果

| 测试项 | 输入 | 预期结果 | 实际结果 | 状态 |
|--------|------|----------|----------|------|
| 扫描性能 | 10,000 文件 | < 10 秒 | _待测试_ | ⏳ |
| UI 滚动 | 1,000 资产 | 60 FPS | _待测试_ | ⏳ |
| PNG 压缩 | 100 MB | > 50% | _待测试_ | ⏳ |
| 内存峰值 | 万级资产 | < 500 MB | _待测试_ | ⏳ |
| 压缩吞吐 | 并发压缩 | > 2 MB/s/core | _待测试_ | ⏳ |

### 如何运行基准测试

```bash
# 1. 准备测试项目
mkdir -p ~/TestProjects/LargeProject
# 复制或生成 10,000+ 图片文件

# 2. 运行应用
open TinyAssets.app

# 3. 执行测试流程
# - 选择测试项目目录
# - 点击"开始扫描"
# - 记录扫描耗时
# - 全选资产
# - 点击"压缩选中"
# - 记录压缩耗时和吞吐量

# 4. 使用 Instruments 验证
# - Profile 应用
# - 分析 Time Profiler 和 Allocations
```

## 持续优化建议

1. **定期性能回归测试**
   - 每次重大功能更新后运行基准测试
   - 使用 Xcode XCTest 自动化性能测试

2. **用户反馈收集**
   - 记录实际使用中的性能数据
   - 收集不同硬件配置的性能表现

3. **性能监控仪表板**
   - 在调试模式下显示实时性能指标
   - 导出性能报告供分析

4. **优化迭代**
   - 识别性能瓶颈
   - 针对性优化
   - 验证优化效果
   - 重复循环

---

## 附录：常用性能分析命令

### 系统资源监控
```bash
# 实时监控应用内存和 CPU
top -pid $(pgrep TinyAssets)

# 详细进程信息
ps aux | grep TinyAssets

# I/O 统计
iostat -w 1
```

### Xcode 命令行工具
```bash
# 导出 Instruments 追踪
instruments -t "Time Profiler" -D trace.trace /path/to/TinyAssets.app

# 分析追踪文件
xctrace list trace.trace
```

---

**性能优化是一个持续的过程。定期使用本指南进行性能分析，确保 TinyAssets 始终保持最佳性能。**

