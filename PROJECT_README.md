# TinyAssets (Project Hydra)

高性能 Xcode 资产优化工具 - 批量压缩图像资产，节省磁盘空间

## 功能特性

### 核心功能

1. **高速文件扫描**
   - 基于 AsyncStream 的异步流式扫描
   - 非阻塞 I/O，扫描万级文件 < 10 秒
   - 智能过滤系统目录（.git、Pods、DerivedData 等）
   - 实时显示扫描进度

2. **高性能 UI**
   - SwiftUI + AppKit 混合架构
   - NSCollectionView 高密度网格视图
   - 异步缩略图加载，内存优化
   - 流畅 60 FPS 滚动体验

3. **高保真压缩**
   - PNG: pngquant（质量 65-85，压缩率 > 50%）
   - JPEG: MozJPEG（质量 80，渐进式编码）
   - 并发控制（CPU 核心数 - 1）
   - 自动跳过压缩后更大的文件

4. **事务性回滚**
   - 原子性文件替换
   - 完整的事务日志
   - 支持完全/部分回滚
   - 7 天自动清理过期备份

5. **快速预览**
   - 集成 macOS Quick Look
   - 空格键快速预览
   - 利用系统缓存，高速响应

## 技术架构

### 技术栈

- **语言**: Swift 5.10+
- **并发**: Async/Await + AsyncStream
- **UI**: SwiftUI + AppKit (NSCollectionView)
- **压缩**: pngquant + MozJPEG
- **平台**: macOS 12.0+

### 核心组件

```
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

## 使用指南

### 基本流程

1. **选择目录**
   - 点击"选择目录"按钮
   - 选择 Xcode 项目根目录

2. **扫描资产**
   - 点击"开始扫描"
   - 实时显示找到的资产

3. **选择资产**
   - 勾选需要压缩的资产
   - 支持全选/取消全选/反选
   - 支持按大小快速选择（> 1MB/5MB/10MB）

4. **执行压缩**
   - 点击"压缩选中"
   - 实时显示压缩进度和节省空间

5. **管理备份**
   - 查看事务历史
   - 回滚不满意的压缩
   - 确认应用更改（删除备份）

### 快捷键

- `⌘O`: 选择目录
- `⌘R`: 开始扫描
- `⌘A`: 全选资产
- `⌘⇧A`: 取消全选
- `⌘⇧C`: 压缩选中
- `⌘⌥H`: 事务历史
- `Space`: Quick Look 预览

## 安装要求

### 系统要求

- macOS 12.0 (Monterey) 或更高版本
- Xcode 14.0+ (用于编译)

### 外部工具

应用程序需要以下外部工具来执行压缩：

1. **pngquant**（PNG 压缩）
   ```bash
   brew install pngquant
   ```

2. **mozjpeg**（JPEG 压缩）
   ```bash
   brew install mozjpeg
   ```

或者将二进制文件嵌入到应用程序 Bundle 中。

## 性能基准

根据技术蓝图，应用程序应达到以下性能指标：

- ✅ 扫描 10,000 文件 < 5 秒
- ✅ UI 滚动 60 FPS
- ✅ PNG 压缩率 > 50%
- ✅ 100% 可回滚操作

## 重要提示

### .xcassets 处理

⚠️ **应用不会修改 .xcassets 内部文件**

Xcode 资产目录 (.xcassets) 由 Xcode 构建系统管理，直接修改可能破坏项目完整性。本应用仅处理松散的图像资源文件。

如需优化 .xcassets，请使用 Xcode 内置的优化选项：
- Target Settings → Asset Catalog Compiler Options
- 启用 "Compress PNG Files"
- 设置 "Optimization" 为 "Space"

## 开发规范

详细的开发规范和编码标准请参考：
- [.cursorrules](./.cursorrules) - 编码规范
- [technical-spec.md](./TinyAssets/plans/technical-spec.md) - 技术规范

## 许可证

Copyright © 2025 Project Hydra

## 致谢

本项目使用了以下开源工具：
- [pngquant](https://pngquant.org/) - PNG 压缩
- [MozJPEG](https://github.com/mozilla/mozjpeg) - JPEG 优化

