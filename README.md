# TinyAssets (Project Hydra) · 高性能 Xcode 资产优化工具

> 批量扫描与压缩 Xcode 项目中的图像资产，以结构化并发与事务回滚保障性能与安全。

![Platform](https://img.shields.io/badge/platform-macOS%2012%2B-lightgrey)
![Language](https://img.shields.io/badge/language-Swift%205.10%2B-orange)
![UI](https://img.shields.io/badge/UI-SwiftUI%20%2B%20AppKit-blue)
![Concurrency](https://img.shields.io/badge/concurrency-async%2Fawait-green)
![Status](https://img.shields.io/badge/status-experimental-yellow)

TinyAssets 是一个面向 iOS / macOS 开发者的 **Xcode 资产优化工具**，在保证画质与可回滚的前提下，帮助你批量压缩项目中的图片资源，节省磁盘与仓库体积，提升构建与同步效率。

---

## 目录

- **[特性亮点](#特性亮点)**
- **[技术指标 / Benchmarks](#技术指标--benchmarks)**
- **[技术栈与架构](#技术栈与架构)**
- **[快速开始](#快速开始)**
- **[使用说明](#使用说明)**
- **[核心模块设计](#核心模块设计)**
- **[Roadmap](#roadmap)**
- **[常见问题 FAQ](#常见问题-faq)**
- **[开发与贡献](#开发与贡献)**
- **[许可证](#许可证)**
- **[致谢](#致谢)**

---

## 特性亮点

### 核心能力

- **高速文件扫描**
  - 基于 `AsyncStream` 的异步流式扫描
  - 非阻塞 I/O，扫描过程中 UI 始终可用
  - 智能过滤 `.git`、`Pods`、`DerivedData`、`build` 等系统/构建目录
  - 实时增量加载资产列表

- **高性能 UI（SwiftUI + AppKit 混合架构）**
  - SwiftUI 负责整体布局、工具栏与统计面板
  - AppKit `NSCollectionView` 实现高密度网格视图
  - 异步缩略图加载 + 内存优化，数千张图像仍然保持顺滑滚动

- **高保真图像压缩**
  - PNG：`pngquant`（质量区间 `65-85`，目标压缩率 > 50%）
  - JPEG：`MozJPEG`（质量 80、渐进式编码）
  - 使用 `TaskGroup` 基于 CPU 核心数控制并发度
  - 自动跳过“压缩后反而更大”的文件，避免无效写入

- **事务性回滚与历史管理**
  - 基于 `FileManager.replaceItemAt` 的原子性文件替换
  - JSON 持久化事务日志，记录每一次修改
  - 支持单次压缩的 **全量回滚** 与 **部分回滚**
  - 启动时自动清理 7 天前的旧备份

- **Quick Look 预览**
  - 集成 macOS Quick Look
  - 选中资产后按下 `Space` 即可快速预览
  - 充分利用系统缓存，几乎无感延迟

---

## 技术指标 / Benchmarks

> 以下为基于技术规范的设计指标（详见 `TinyAssets/plans/technical-spec.md`），实际表现取决于项目规模与机器配置。

- **扫描性能**
  - ✅ 扫描 10,000 个文件：目标 < **5 秒**
  - ✅ 扫描 100,000 个文件：目标 < **30 秒**
  - ✅ 完整过程主线程无阻塞，UI 始终可响应

- **UI 性能**
  - ✅ 高密度资产网格滚动保持 **60 FPS**
  - ✅ 同时展示 1,000+ 资产缩略图无明显卡顿
  - ✅ 针对万级资产场景内存占用目标 < **500 MB**

- **压缩效果**
  - ✅ PNG 平均压缩率目标 **> 50%**（quality 65–85）
  - ✅ JPEG 平均压缩率目标 **> 30%**（quality 80，progressive）
  - ✅ 压缩吞吐量目标：**≥ 2 MB/s/核心**

- **安全性与可回滚性**
  - ✅ 所有写入均通过事务与备份管理
  - ✅ 100% 操作可回滚（单文件 & 整个事务）

---

## 技术栈与架构

### 技术栈

- **语言**：Swift 5.10+
- **并发模型**：`async/await` + `AsyncStream` + `TaskGroup`
- **UI 框架**：SwiftUI + AppKit（`NSCollectionView`）
- **图像压缩**：`pngquant` + `MozJPEG`
- **平台要求**：macOS 12.0 (Monterey) 及以上

### 目录结构概览

```text
TinyAssets/
├── Models/              # 数据模型
│   ├── AssetItem.swift
│   ├── TransactionLog.swift
│   ├── CompressionResult.swift
│   └── StatisticsData.swift
├── Services/            # 业务逻辑
│   ├── AssetScanner.swift
│   ├── CompressionEngine.swift
│   ├── TransactionManager.swift
│   ├── PNGQuantWrapper.swift
│   ├── MozJPEGWrapper.swift
│   └── QuickLookManager.swift
├── ViewModels/          # 视图模型
│   ├── AssetViewModel.swift
│   └── CompressionViewModel.swift
└── Views/               # 用户界面
    ├── ContentView.swift
    ├── AssetGridView.swift
    └── TransactionHistoryView.swift
```

### 关键设计点

- **结构化并发**
  - `AssetScanner` 通过 `AsyncStream<AssetItem>` 流式输出扫描结果
  - `CompressionEngine` 使用 `TaskGroup` 控制最大并发数（`CPU 核心数 - 1`）

- **文件系统访问**
  - 统一基于 `URLResourceKey` 一次性拉取元数据
  - 优先展示 `totalFileAllocatedSize`，更符合真实磁盘占用

- **UI 分层**
  - SwiftUI：窗口、菜单、工具栏、统计面板、弹窗
  - AppKit：资产网格、滚动性能与内存控制

---

## 快速开始

### 环境要求

- macOS 12.0 (Monterey) 或更高版本
- Xcode 14.0+（用于编译与运行）

### 安装压缩工具（必需）

使用 Homebrew 安装 `pngquant` 与 `mozjpeg`：

```bash
brew install pngquant
brew install mozjpeg
```

> 也可以将这两个工具的二进制嵌入到 App Bundle 中，避免对 Homebrew 的依赖。

### 构建与运行

1. 克隆仓库：

   ```bash
   git clone https://github.com/your-name/TinyAssets.git
   cd TinyAssets
   ```

2. 使用 Xcode 打开工程（双击 `.xcodeproj` 或在 Xcode 中 `Open` 仓库目录）。

3. 选择 `TinyAssets` 目标，运行到本机（`⌘R`）。

---

## 使用说明

### 1. 选择目录

- 打开应用后，点击工具栏中的“选择目录…”
- 建议选择 **Xcode 项目根目录**，便于结合压缩历史进行去重与跳过已压缩文件

> 快捷键：`⌘O`

### 2. 扫描资产（非阻塞）

- 点击“开始扫描”
- 扫描过程会实时在网格中增量展示发现的图像资产
- 支持边扫描边滚动浏览与筛选

> 快捷键：`⌘R`

### 3. 选择需要压缩的资产

- 在网格中勾选/取消勾选单个资产
- 支持：
  - 全选已扫描资产
  - 取消全选
  - 反选
  - 根据尺寸一键选择大图（例如：≥ 1MB / 5MB / 10MB）

> 快捷键：
>
> - `⌘A`：全选资产  
> - `⌘⇧A`：取消全选  

### 4. 执行压缩

1. 点击“压缩选中”
2. TinyAssets 会进行 **预检查**：
   - 是否选中了文件
   - 是否存在支持的格式（PNG / JPEG）
   - 所需压缩工具 (`pngquant` / `mozjpeg`) 是否安装完备
3. 预检查通过后：
   - 显示压缩进度弹窗与实时统计
   - 按 CPU 核心数自动控制并发压缩任务
   - 自动记录每个文件的压缩结果与节省空间

> 快捷键：`⌘⇧C`

### 5. 管理事务与备份

- 通过“事务历史”面板查看每一次压缩事务：
  - 每个事务包含若干 `FileOperation`
  - 展示原始大小、压缩后大小、节省的空间与时间戳
- 支持：
  - 对单个事务执行“完全回滚”
  - 对选定的操作执行“部分回滚”
  - 在确认无误后删除备份文件以释放磁盘空间
- 应用启动时会自动清理 **7 天前** 的旧备份

> 快捷键：`⌘⌥H` 打开事务历史

### 6. 快速预览

- 在网格中选中图像
- 按 `Space` 触发 Quick Look 预览，快速对比压缩前后的视觉效果

> 快捷键：`Space`

---

## 核心模块设计

### AssetScanner · 高性能资产扫描器

- 使用 `AsyncStream` 流式推送 `AssetItem`
- 递归遍历目录树，按需跳过以下目录：
  - `.git` / `Pods` / `DerivedData` / `build` / `.build` / `xcuserdata` / `node_modules` / `.swiftpm` 等
- 最小文件大小阈值（默认 1KB）过滤微小资源噪音
- 可选：结合 `CompressionHistoryManager` 跳过已压缩文件并统计跳过数量

### CompressionEngine · 并发压缩协调器

- `actor` 保证并发安全
- 根据 `AssetItem` 文件类型选择 `pngquant` 或 `mozjpeg`
- 使用 `TaskGroup` 控制最大并发数：
  - 通常为 `CPU 核心数 - 1`
- 通过回调实时上报进度与结果，供 UI 层展示

### TransactionManager · 事务与备份管理

- 使用 `FileManager.replaceItemAt` 实现原子替换
- 按事务 ID 将所有文件操作组织成 `TransactionLog`
- 事务日志以 JSON 持久化到：

  ```text
  ~/Library/Application Support/TinyAssets/
  ├── transactions/
  └── backups/
  ```

- 支持：
  - 单事务全量回滚
  - 单文件级别回滚
  - 应用更改后清理备份

### CompressionHistoryManager · 压缩历史去重

- 针对每个项目根目录维护独立的压缩历史
- 判断文件是否已压缩时：
  - 使用相对路径
  - 检查文件是否被修改（哈希 / 元数据）
- 若检测到文件已变化，则自动移除过期记录，避免误跳过

---

## Roadmap

更多未来计划详见 `TinyAssets/plans/technical-spec.md`，部分方向如下：

- **阶段 2 功能**
  - 重复文件检测（基于 MD5 / SHA-256 内容哈希）
  - WebP 转换与更现代图像格式支持
  - 批量重命名，规范化资源命名
  - 导出压缩报告（PDF / CSV）

- **性能与智能化**
  - 增量扫描：仅扫描变更文件
  - 基于机器学习的压缩参数推荐
  - 分布式压缩（结合多台机器并行处理）

---

## 常见问题 FAQ

### Q1：TinyAssets 会修改 `.xcassets` 吗？

不会。

> ⚠️ **TinyAssets 不会修改任何 `.xcassets` 内部文件。**

`.xcassets` 由 Xcode 构建系统管理，强行修改可能导致：

- 资源完整性校验失败
- 破坏 App Thinning / Slicing
- 不符合 Asset Catalog 的设计约束

TinyAssets 仅处理 **松散的图像资源文件**。  
如需优化 `.xcassets`，建议使用 Xcode 内置选项：

- Target → Asset Catalog Compiler Options
  - 勾选 **“Compress PNG Files”**
  - 将 **“Optimization”** 设置为 **“Space”**

---

### Q2：压缩是否安全？如何回滚？

- 所有写入都通过 `TransactionManager` 管理：
  - 先备份原文件到 `Application Support/TinyAssets/backups/`
  - 再执行原子替换
- 如果压缩效果不理想：
  - 可对整个事务一键回滚
  - 或只回滚某几个文件
- 备份保留期默认 7 天，可在事务面板中提前清理

---

### Q3：如果压缩中途崩溃怎么办？

- 压缩过程中的文件操作被事务日志完整记录
- 下次启动时：
  - 仍可通过事务历史面板查看已应用的操作
  - 若有异常，可手动触发回滚，恢复到压缩前状态

---

## 开发与贡献

欢迎通过以下方式参与改进 TinyAssets：

- 提交 Issue：反馈 Bug、性能问题或新需求
- 发起 Pull Request：优化扫描 / 压缩逻辑，或改进 UI 与交互体验
- 参考规范：
  - `.cursorrules`：编码规范
  - `TinyAssets/plans/technical-spec.md`：详细技术设计与性能目标

建议在提交代码前：

- 运行现有测试（如有）
- 确认在 macOS 12+ 的实际项目上完成一次完整压缩流程验证

---

## 许可证

Copyright © 2025 Project Hydra  

（可根据实际需要补充具体许可证，如 MIT / Apache-2.0 等）

---

## 致谢

TinyAssets 使用了以下优秀的开源组件与工具：

- [pngquant](https://pngquant.org/) — 高质量 PNG 压缩
- [MozJPEG](https://github.com/mozilla/mozjpeg) — 高保真 JPEG 优化
