# 压缩预检查和错误处理系统

## 🎯 核心功能

完整的压缩前预检查系统，确保用户在任何失败情况下都能看到清晰的提示和操作指引。

---

## ✨ 主要特性

### 1. 智能预检查
- ✅ 自动检测选中资产
- ✅ 验证文件格式支持（PNG/JPEG）
- ✅ 检测压缩工具可用性
- ✅ 缓存检测结果（60秒）

### 2. 工具安装指引
- 📦 清晰的工具说明
- 💻 一键复制安装命令
- 📋 详细安装步骤
- 🔄 安装后刷新检测

### 3. 全面错误处理
- 17 种错误情况全覆盖
- 每个错误都有日志 + 弹窗
- 技术错误转为用户友好消息
- 部分失败也有明确统计

---

## 🔍 预检查流程

```
点击「压缩选中」
    ↓
自动预检查
    ↓
┌─────────┴─────────┐
│                   │
✅ 通过           ❌ 失败
│                   │
开始压缩          显示原因
│                   ↓
压缩结果        ┌────────────┬──────────┐
│              │ 缺少工具    │ 其他错误 │
成功/失败统计   ├────────────┼──────────┤
               │ 安装指引弹窗 │ 错误弹窗  │
               └────────────┴──────────┘
```

---

## 📋 17 种错误情况

### UI 层（2 种）
1. 未选中资产 → 按钮置灰
2. 正在压缩中 → 按钮置灰

### 预检查层（2 种）
3. 没有支持的格式 → 弹窗提示
4. 缺少压缩工具 → 安装指引弹窗

### 引擎层（4 种）
5. Engine 未初始化 → 弹窗 + 日志
6. 事务创建失败 → 弹窗 + 日志
7. 引擎正在压缩 → 弹窗 + 日志
8. 用户取消操作 → 静默中断

### 文件处理层（5 种）
9. 不支持的格式 → 弹窗 + 日志
10. pngquant 未找到 → 安装指引
11. pngquant 执行失败 → 弹窗 + 日志
12. mozjpeg 未找到 → 安装指引
13. mozjpeg 执行失败 → 弹窗 + 日志

### 事务层（4 种）
14. TransactionManager 为 nil → 弹窗 + 日志
15. 备份文件失败 → 弹窗 + 日志
16. 替换文件失败 → 弹窗 + 日志
17. 部分文件失败 → 结果统计弹窗

---

## 🎨 用户界面

### 错误弹窗
```
┌─────────────────────────┐
│ ⚠️  无法开始压缩         │
├─────────────────────────┤
│ 选中的文件格式不支持：  │
│ heic                    │
│                         │
│ 仅支持 PNG 和 JPEG 格式 │
│                         │
│        [ 确定 ]          │
└─────────────────────────┘
```

### 安装指引弹窗（600x500）
```
┌──────────────────────────────────┐
│ 🔧 压缩工具安装指引        [X]   │
├──────────────────────────────────┤
│                                  │
│ TinyAssets 需要以下压缩工具：    │
│                                  │
│ ┌──────────────────────────┐    │
│ │ 📦 pngquant              │    │
│ │ PNG 图像压缩工具          │    │
│ │                          │    │
│ │ brew install pngquant [📋]│    │
│ └──────────────────────────┘    │
│                                  │
│ ┌──────────────────────────┐    │
│ │ 📦 mozjpeg               │    │
│ │ JPEG 图像优化工具         │    │
│ │                          │    │
│ │ brew install mozjpeg  [📋]│    │
│ └──────────────────────────┘    │
│                                  │
│ 📋 安装步骤：                   │
│  1️⃣  安装 Homebrew             │
│  2️⃣  安装压缩工具              │
│  3️⃣  验证安装                  │
│                                  │
│ 💡 安装完成后，请重启应用      │
│                                  │
├──────────────────────────────────┤
│ [🔄 刷新检测]      [ 关闭 ]     │
└──────────────────────────────────┘
```

---

## 📝 日志示例

### 成功日志
```
🚀 用户点击「压缩选中」
🔍 开始预检查...
✅ 预检查通过
   - 选中资产：10 个
   - PNG 文件：6 个
   - JPEG 文件：4 个
   - pngquant: /opt/homebrew/bin/pngquant
   - cjpeg: /opt/homebrew/bin/cjpeg
✅ 预检查通过，开始压缩...
🚀 开始压缩 10 个资产
✅ 事务已开始: 550e8400-e29b-41d4-a716-446655440000
✅ 压缩完成：成功 10 个，失败 0 个
   节省空间：25.6 MB
✅ 事务已提交
✅ 全部压缩成功：10 个文件
```

### 失败日志
```
🚀 用户点击「压缩选中」
🔍 开始预检查...
❌ 预检查失败：缺少必要的压缩工具
   - pngquant: 未找到
   - mozjpeg: 未找到
```

---

## 🛠 工具安装

### macOS (推荐使用 Homebrew)

```bash
# 1. 安装 Homebrew（如果还没有）
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# 2. 安装压缩工具
brew install pngquant mozjpeg

# 3. 验证安装
pngquant --version
cjpeg -version
```

### ⚠️ 重要：App Sandbox 权限

应用已配置必要的沙盒权限以访问压缩工具：

**允许访问的目录**：
- `/opt/homebrew/bin/` (Apple Silicon Mac)
- `/usr/local/bin/` (Intel Mac)
- `/usr/bin/` (系统默认)
- `/opt/mozjpeg/bin/` (mozjpeg 专用)

**如果遇到 "文件不存在" 错误**：
1. 确认工具已安装：`which pngquant`
2. 检查应用权限配置
3. 重新编译应用
4. 查看详细说明：`plans/debug/2025-11-05-sandbox-permissions.md`

### 工具说明

**pngquant**
- PNG 图像压缩工具
- 可减少 50-80% 文件大小
- 保持视觉质量

**mozjpeg**
- JPEG 图像优化工具
- 更好的压缩效果
- 渐进式编码

---

## 🔧 技术实现

### 关键类

```swift
// 预检查器
actor PreflightChecker {
    static let shared = PreflightChecker()
    func performPreflightCheck(assets: [AssetItem]) async -> PreflightResult
}

// 工具安装指引
struct ToolInstallationGuide {
    let toolName: String
    let installCommand: String
    let description: String
}

// 视图模型扩展
@Published var showErrorAlert = false
@Published var errorTitle: String = ""
@Published var errorMessage: String = ""
@Published var showInstallGuide = false
@Published var missingTools: [ToolInstallationGuide] = []
```

### 工具查找顺序

```swift
1. Bundle.main (应用内置)
2. /usr/local/bin/
3. /opt/homebrew/bin/
4. /usr/bin/
5. /opt/mozjpeg/bin/ (mozjpeg 专用)
6. which 命令动态查找
```

---

## 📊 改进对比

### Before（之前）
- ❌ 点击压缩无反应
- ❌ 不知道为什么失败
- ❌ 需要手动查看日志
- ❌ 不知道如何解决

### After（现在）
- ✅ 预检查自动进行
- ✅ 失败原因清晰展示
- ✅ 日志自动输出
- ✅ 提供安装指引
- ✅ 一键复制命令
- ✅ 刷新检测功能

---

## 🎯 设计原则

1. **用户永远不应该猜测**
   - 所有错误都有明确提示
   
2. **错误消息应该指向解决方案**
   - 不只说"缺少工具"，还说"如何安装"
   
3. **日志应该详细但不干扰用户**
   - 控制台输出详细信息
   - 弹窗只显示关键内容
   
4. **UI 反馈应该及时且清晰**
   - 预检查在点击后立即执行
   - 弹窗在合适的时机出现
   
5. **异常应该被捕获而不是吞噬**
   - 所有错误都被处理并展示

---

## 📁 相关文件

| 文件 | 作用 |
|------|------|
| `Services/PreflightChecker.swift` | 预检查核心逻辑 |
| `ViewModels/AssetViewModel.swift` | 错误状态管理 |
| `ViewModels/CompressionViewModel.swift` | 压缩错误处理 |
| `Views/ContentView.swift` | 弹窗和UI展示 |
| `plans/debug/2025-11-05-preflight-check-system.md` | 详细文档 |

---

## 🚀 使用示例

### 场景：首次使用

```
1. 用户打开应用
2. 选择目录并扫描
3. 选择一些 PNG 文件
4. 点击「压缩选中」
5. 🎯 自动弹出工具安装指引
6. 用户看到需要安装 pngquant
7. 点击复制按钮，复制安装命令
8. 在终端执行：brew install pngquant
9. 回到应用，点击「刷新检测」
10. ✅ 检测通过，关闭窗口
11. 再次点击「压缩选中」
12. ✅ 开始压缩并成功完成
```

---

## ✅ 总结

**完整的预检查和错误处理体系**
- 17 种错误情况全覆盖
- 用户友好的错误提示  
- 详细的工具安装指引
- 统一的日志输出规范
- 优雅的错误降级机制

**零猜测，零困惑，一切都有明确反馈！** 🎉

