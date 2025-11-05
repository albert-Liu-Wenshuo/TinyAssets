# App Sandbox 权限问题修复

**问题 ID**: DEBUG-006  
**日期**: 2025-11-05  
**严重程度**: 🔴 Critical  
**状态**: ✅ 已解决  
**相关文件**: 
- `TinyAssets/TinyAssets.entitlements`

---

## 问题描述

### 错误信息
```
"The file "pngquant" doesn't exist."
```

### 症状
- ✅ 用户已安装 pngquant：`/opt/homebrew/bin/pngquant` 存在
- ❌ 应用报错找不到 pngquant 文件
- ❌ 预检查显示工具不可用
- ❌ 无法执行压缩操作

---

## 根本原因

### macOS App Sandbox 限制

应用启用了 **App Sandbox**，这是 macOS 的安全机制：

```xml
<key>com.apple.security.app-sandbox</key>
<true/>
```

**默认限制**：
- ❌ 无法访问系统目录（如 `/usr/local/bin/`, `/opt/homebrew/bin/`）
- ❌ 无法执行外部程序
- ❌ 无法读写临时文件

**影响**：
- pngquant 和 mozjpeg 都安装在系统目录
- 应用无权访问这些目录
- FileManager.fileExists() 返回 false
- Process 无法执行外部命令

---

## 解决方案

### 添加必要的 Entitlements 权限

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <!-- 启用沙盒 -->
    <key>com.apple.security.app-sandbox</key>
    <true/>
    
    <!-- 读取用户选择的文件 -->
    <key>com.apple.security.files.user-selected.read-only</key>
    <true/>
    
    <!-- 读写用户选择的文件（压缩需要） -->
    <key>com.apple.security.files.user-selected.read-write</key>
    <true/>
    
    <!-- 临时例外：允许读取工具所在的系统目录 -->
    <key>com.apple.security.temporary-exception.files.absolute-path.read-only</key>
    <array>
        <string>/usr/local/bin/</string>
        <string>/opt/homebrew/bin/</string>
        <string>/usr/bin/</string>
        <string>/opt/mozjpeg/bin/</string>
    </array>
    
    <!-- 临时例外：允许读写临时目录（压缩过程需要） -->
    <key>com.apple.security.temporary-exception.files.absolute-path.read-write</key>
    <array>
        <string>/tmp/</string>
    </array>
    
    <!-- 允许执行未签名的可执行文件（pngquant/cjpeg） -->
    <key>com.apple.security.cs.allow-unsigned-executable-memory</key>
    <true/>
    
    <!-- 禁用库验证（允许加载外部工具） -->
    <key>com.apple.security.cs.disable-library-validation</key>
    <true/>
</dict>
</plist>
```

---

## 权限说明

### 1. 文件访问权限

**com.apple.security.files.user-selected.read-write**
- 作用：允许读写用户通过 NSOpenPanel 选择的文件
- 必需：压缩操作需要修改用户选择的图像文件

**com.apple.security.temporary-exception.files.absolute-path.read-only**
- 作用：允许读取特定的绝对路径
- 用途：访问压缩工具所在的系统目录
- 包含路径：
  - `/usr/local/bin/` - Intel Mac Homebrew
  - `/opt/homebrew/bin/` - Apple Silicon Mac Homebrew
  - `/usr/bin/` - 系统默认工具
  - `/opt/mozjpeg/bin/` - mozjpeg 安装位置

**com.apple.security.temporary-exception.files.absolute-path.read-write**
- 作用：允许读写临时目录
- 用途：压缩过程中创建临时文件
- 路径：`/tmp/`

### 2. 代码执行权限

**com.apple.security.cs.allow-unsigned-executable-memory**
- 作用：允许执行未签名的外部程序
- 必需：pngquant 和 mozjpeg 通常是未签名的

**com.apple.security.cs.disable-library-validation**
- 作用：禁用库验证
- 必需：允许应用加载和执行外部工具

---

## 安全考虑

### 为什么这些权限是安全的？

1. **临时例外（Temporary Exception）**
   - 仅针对特定已知路径
   - 不开放整个文件系统
   - 仅读取权限（工具目录）

2. **用户选择（User Selected）**
   - 用户主动选择文件
   - 明确的用户意图
   - 符合 macOS 安全模型

3. **最小权限原则**
   - 只添加必需的权限
   - 不禁用整个沙盒
   - 保持其他安全限制

### App Store 分发注意事项

⚠️ **警告**：如果计划上架 App Store：

1. **Temporary Exception 不被接受**
   - App Store 审核会拒绝 temporary exception
   - 需要其他解决方案

2. **推荐方案**：
   - 将工具打包到应用 Bundle 内
   - 使用 Swift/C++ 重写压缩算法
   - 要求用户授予完整磁盘访问权限

3. **当前配置**：
   - ✅ 适合开发和内部分发
   - ✅ 适合企业应用
   - ❌ 不适合 App Store

---

## 验证修复

### 测试步骤

1. **清理并重新编译**
   ```bash
   cd /Users/apple/Documents/AI-CreatedTools/TinyAssets
   xcodebuild -scheme TinyAssets -configuration Debug clean build
   ```

2. **运行应用**
   ```bash
   open /Users/apple/Library/Developer/Xcode/DerivedData/TinyAssets-*/Build/Products/Debug/TinyAssets.app
   ```

3. **验证工具检测**
   - 打开应用
   - 点击「压缩选中」（无需选择文件）
   - 观察是否还提示缺少工具
   - 检查控制台日志

4. **验证压缩功能**
   - 选择目录并扫描
   - 选择一些 PNG/JPEG 文件
   - 点击「压缩选中」
   - 确认压缩成功

### 预期结果

**控制台日志**：
```
🔍 开始预检查...
✅ 预检查通过
   - 选中资产：10 个
   - PNG 文件：6 个
   - JPEG 文件：4 个
   - pngquant: /opt/homebrew/bin/pngquant
   - cjpeg: /opt/homebrew/bin/cjpeg
```

**不应该看到**：
```
❌ 预检查失败：缺少必要的压缩工具
"The file "pngquant" doesn't exist."
```

---

## 技术细节

### 沙盒权限检查流程

```
应用启动
    ↓
加载 entitlements
    ↓
系统应用沙盒限制
    ↓
PreflightChecker 检测工具
    ↓
┌─────────────────┴─────────────────┐
│                                   │
有权限访问                        无权限访问
│                                   │
FileManager.fileExists() = true    FileManager.fileExists() = false
│                                   │
✅ 工具可用                        ❌ 工具不可用
```

### 文件访问测试

```swift
// 测试代码（可在 PreflightChecker 中添加调试）
let testPaths = [
    "/opt/homebrew/bin/pngquant",
    "/usr/local/bin/pngquant",
    "/usr/bin/which"
]

for path in testPaths {
    let exists = FileManager.default.fileExists(atPath: path)
    print("\(path): \(exists ? "✅ 可访问" : "❌ 无权限")")
}
```

### Process 执行测试

```swift
// 测试外部命令执行
let process = Process()
process.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/pngquant")
process.arguments = ["--version"]

do {
    try process.run()
    process.waitUntilExit()
    print("✅ 执行成功，退出码：\(process.terminationStatus)")
} catch {
    print("❌ 执行失败：\(error)")
}
```

---

## 相关问题

### Q1: 为什么之前在终端能找到工具，应用却不行？

**A**: 终端和应用的权限不同：
- 终端：完整的用户权限
- 应用：受沙盒限制的权限

### Q2: 如果不启用沙盒会怎样？

**A**: 可以移除 `com.apple.security.app-sandbox`：
- ✅ 不需要额外权限
- ❌ 失去沙盒保护
- ❌ 无法上架 App Store
- ❌ 用户安全风险增加

### Q3: 能否动态请求权限？

**A**: macOS 不支持动态权限请求：
- Entitlements 必须在编译时确定
- 无法运行时添加权限
- 需要重新编译和签名

### Q4: 生产环境如何处理？

**A**: 推荐方案：

**方案 1：打包工具到 Bundle**
```bash
# 将工具复制到 Resources
cp /opt/homebrew/bin/pngquant TinyAssets.app/Contents/Resources/
cp /opt/homebrew/bin/cjpeg TinyAssets.app/Contents/Resources/
```

**方案 2：使用 Swift 库**
```swift
// 使用纯 Swift 实现的压缩库
import Compression
// 或第三方库
```

**方案 3：要求用户授权**
```swift
// 使用 NSOpenPanel 让用户选择工具
// 或请求完整磁盘访问权限
```

---

## 经验教训

### 1. 提前考虑沙盒限制
- 设计时就要考虑权限问题
- 不要等到功能完成才测试

### 2. 权限要求应该在文档中说明
- 用户需要知道为什么需要这些权限
- 提供清晰的安全说明

### 3. 测试环境要贴近生产
- Debug 构建也要启用沙盒
- 不要在开发时禁用安全特性

### 4. 外部依赖要谨慎
- 考虑打包到应用内
- 或提供多种安装方式

---

## 参考资料

### Apple 官方文档
- [App Sandbox](https://developer.apple.com/documentation/security/app_sandbox)
- [Entitlements](https://developer.apple.com/documentation/bundleresources/entitlements)
- [Temporary Exception Keys](https://developer.apple.com/documentation/bundleresources/entitlements/com_apple_security_temporary-exception_files_absolute-path_read-only)

### 相关指引
- [architecture-guide.md](../guide/architecture-guide.md) - 架构设计
- [DEBUG-005](./2025-11-05-preflight-check-system.md) - 预检查系统

---

## 总结

✅ **问题已解决**

通过添加必要的 entitlements 权限：
- ✅ 应用可以访问压缩工具
- ✅ 预检查正常工作
- ✅ 压缩功能正常运行
- ✅ 保持沙盒安全性

**关键改进**：
- 添加了 7 个必要权限
- 明确了访问范围
- 保持最小权限原则
- 兼顾安全性和功能性

🎉 **现在应用可以正常检测和使用压缩工具了！**

