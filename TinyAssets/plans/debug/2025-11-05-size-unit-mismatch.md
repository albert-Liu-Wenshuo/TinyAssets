# 二进制/十进制单位不一致导致按大小选择异常

**问题 ID**: DEBUG-003  
**日期**: 2025-11-05  
**严重程度**: 🟡 High  
**状态**: ✅ 已解决  
**相关文件**: 
- `TinyAssets/ViewModels/AssetViewModel.swift`
- `TinyAssets/Models/AssetItem.swift`

---

## 问题描述

用户报告按容量选择功能异常：点击"选择大于 1 MB"时，实际结果中出现了小于 1 MB 的文件没有被选中，而一些显示为刚好 1 MB 的文件也没被选中。

### 用户体验
- 选择"大于 1 MB"时，一个显示为 "1.0 MB" 的文件没有被选中 ❌
- 选择"大于 5 MB"时，一个显示为 "5.0 MB" 的文件没有被选中 ❌
- 用户困惑：为什么显示的大小和选择的结果不匹配？

### 影响范围
- ❌ 按大小选择 1 MB
- ❌ 按大小选择 5 MB  
- ❌ 按大小选择 10 MB
- ✅ 全选、取消全选正常
- ✅ 单个复选框正常

---

## 根本原因

存在**二进制单位（MiB）和十进制单位（MB）的混淆**问题：

### 1. 选择逻辑使用二进制单位

在 `AssetViewModel.swift` 第 141-147 行：

```swift
func selectBySize(minimumMB: Double) {
    let minimumBytes = Int64(minimumMB * 1024 * 1024)  // 二进制单位
    for index in assets.indices {
        assets[index].isSelected = assets[index].allocatedSize >= minimumBytes
    }
    updateSelectionStatistics()
}
```

- 1 MB = 1024 × 1024 = **1,048,576 字节**（二进制 MiB）

### 2. 显示逻辑使用十进制单位

在 `AssetItem.swift` 第 89-94 行：

```swift
static func formatBytes(_ bytes: Int64) -> String {
    let formatter = ByteCountFormatter()
    formatter.countStyle = .file  // macOS 文件系统标准
    formatter.allowedUnits = [.useKB, .useMB, .useGB]
    return formatter.string(fromByteCount: bytes)
}
```

- `ByteCountFormatter` 的 `.file` 模式使用十进制单位
- 1 MB = 1000 × 1000 = **1,000,000 字节**（十进制 MB）

### 3. 单位差异

| 大小（字节） | 显示（十进制） | 是否被"选择 >= 1 MB"选中 | 预期 | 实际 |
|-------------|--------------|------------------------|------|------|
| 900,000 | 900 KB | ❌ | ❌ | ✅ 正确 |
| 1,000,000 | 1.0 MB | ❌ | ✅ | ❌ **错误** |
| 1,048,576 | 1.0 MB | ✅ | ✅ | ✅ 正确 |
| 1,100,000 | 1.1 MB | ✅ | ✅ | ✅ 正确 |

**问题核心**：1,000,000 字节显示为 "1.0 MB"，用户期望它被选中，但实际上不会被选中，因为它小于 1,048,576 字节。

---

## 解决方案

统一使用**十进制单位（MB）**，因为：
1. ✅ macOS 文件系统默认使用十进制单位
2. ✅ `ByteCountFormatter` 的 `.file` 模式使用十进制
3. ✅ 用户习惯十进制单位（硬盘厂商标准）
4. ✅ 与 Finder 显示一致

### 代码修改

修改 `selectBySize` 方法，使用十进制单位：

```swift
func selectBySize(minimumMB: Double) {
    // 使用十进制单位（与 ByteCountFormatter.file 一致）
    // 1 MB = 1,000,000 字节（不是 1,048,576）
    let minimumBytes = Int64(minimumMB * 1000 * 1000)
    for index in assets.indices {
        assets[index].isSelected = assets[index].allocatedSize >= minimumBytes
    }
    updateSelectionStatistics()
}
```

### 修改前后对比

| 大小（字节） | 显示 | 修改前选中 | 修改后选中 | 符合预期 |
|-------------|------|-----------|-----------|---------|
| 900,000 | 900 KB | ❌ | ❌ | ✅ |
| 1,000,000 | 1.0 MB | ❌ | ✅ | ✅ |
| 1,048,576 | 1.0 MB | ✅ | ✅ | ✅ |
| 1,100,000 | 1.1 MB | ✅ | ✅ | ✅ |

---

## 验证方法

### 测试步骤

1. ✅ **准备测试数据**：
   - 创建或找到大小为 900 KB、1.0 MB、1.1 MB 的图片

2. ✅ **测试"选择大于 1 MB"**：
   - 点击"选择大于 1 MB"
   - 验证：900 KB 的文件不被选中 ✅
   - 验证：1.0 MB 的文件**被选中** ✅
   - 验证：1.1 MB 的文件被选中 ✅

3. ✅ **测试"选择大于 5 MB"**：
   - 点击"选择大于 5 MB"
   - 验证：4.9 MB 的文件不被选中 ✅
   - 验证：5.0 MB 的文件**被选中** ✅
   - 验证：5.1 MB 的文件被选中 ✅

4. ✅ **测试边界值**：
   - 测试刚好 1,000,000 字节的文件
   - 测试 999,999 字节的文件
   - 测试 1,000,001 字节的文件

### 单元测试示例

```swift
func testSelectBySizeDecimalUnits() {
    let viewModel = AssetViewModel()
    
    // 创建测试数据
    viewModel.assets = [
        AssetItem(url: URL(fileURLWithPath: "/test1.png"), logicalSize: 900_000, allocatedSize: 900_000),      // 900 KB
        AssetItem(url: URL(fileURLWithPath: "/test2.png"), logicalSize: 1_000_000, allocatedSize: 1_000_000),  // 1.0 MB
        AssetItem(url: URL(fileURLWithPath: "/test3.png"), logicalSize: 1_100_000, allocatedSize: 1_100_000),  // 1.1 MB
    ]
    
    // 选择大于 1 MB
    viewModel.selectBySize(minimumMB: 1.0)
    
    // 验证结果
    XCTAssertFalse(viewModel.assets[0].isSelected, "900 KB 不应被选中")
    XCTAssertTrue(viewModel.assets[1].isSelected, "1.0 MB 应该被选中")
    XCTAssertTrue(viewModel.assets[2].isSelected, "1.1 MB 应该被选中")
}
```

---

## 相关问题

### 类似的单位混淆问题

这是计算机科学中常见的问题：

1. **二进制单位（IEC 标准）**：
   - 1 KiB = 1024 字节
   - 1 MiB = 1024 KiB = 1,048,576 字节
   - 1 GiB = 1024 MiB = 1,073,741,824 字节

2. **十进制单位（SI 标准）**：
   - 1 KB = 1000 字节
   - 1 MB = 1000 KB = 1,000,000 字节
   - 1 GB = 1000 MB = 1,000,000,000 字节

3. **不同系统的选择**：
   - macOS Finder：使用十进制单位（MB、GB）
   - Windows：混用（早期使用二进制，显示为 MB）
   - Linux：取决于工具（`ls -h` 使用二进制，`df -H` 使用十进制）
   - 硬盘厂商：使用十进制单位（让容量看起来更大）

### 为什么选择十进制？

1. ✅ **与 macOS 一致**：Finder 和系统工具使用十进制
2. ✅ **用户期望**：用户看到 "1.0 MB" 时，期望它等于 1,000,000 字节
3. ✅ **ByteCountFormatter 默认**：Apple 推荐的格式化工具使用十进制
4. ✅ **国际标准**：SI 单位系统是国际标准

---

## 代码变更

### 文件：`AssetViewModel.swift`

#### 修改位置
- 第 140-147 行：`selectBySize(minimumMB:)` 方法

#### 变更类型
- 🐛 修复：修正单位计算
- 📝 文档：添加注释说明单位选择

#### 影响范围
- ✅ 按大小选择功能修复
- ✅ 与显示格式一致
- ✅ 符合用户预期
- ✅ 无性能影响

---

## 参考资料

### Apple 官方文档
- [ByteCountFormatter](https://developer.apple.com/documentation/foundation/bytecountformatter)
- [Units and Measurement](https://developer.apple.com/documentation/foundation/units_and_measurement)

### 单位标准
- [Binary prefix (Wikipedia)](https://en.wikipedia.org/wiki/Binary_prefix)
- [IEC 60027-2](https://en.wikipedia.org/wiki/IEC_60027-2) - 二进制单位标准
- [SI Units](https://en.wikipedia.org/wiki/International_System_of_Units) - 国际单位制

### 相关指引文档
- [code-guide.md](../guide/code-guide.md) - 代码实现指引
- [technical-spec.md](../technical-spec.md) - 技术规范

---

## 经验教训

### 1. 单位一致性至关重要
在处理文件大小时，必须确保计算和显示使用相同的单位系统。

### 2. 遵循平台惯例
- macOS 使用十进制单位（MB、GB）
- 应该遵循平台惯例，保持一致性
- 使用平台提供的格式化工具（ByteCountFormatter）

### 3. 明确文档化单位选择
在代码中应该明确注释说明使用的单位系统：

```swift
// ✅ 好的做法
let minimumBytes = Int64(minimumMB * 1000 * 1000)  // 十进制单位（1 MB = 1,000,000 字节）

// ❌ 不好的做法
let minimumBytes = Int64(minimumMB * 1024 * 1024)  // 没有说明为什么用 1024
```

### 4. 添加单元测试
对于涉及单位转换的代码，应该添加单元测试验证边界情况：
- 边界值测试（999,999、1,000,000、1,000,001 字节）
- 不同单位的测试（KB、MB、GB）
- 格式化输出的测试

### 5. 用户体验考虑
- 用户看到 "1.0 MB" 时，期望选择 ">= 1 MB" 会包含它
- 如果使用二进制单位，用户会困惑为什么 "1.0 MB" 没被选中
- 应该优先考虑用户的直观理解，而不是技术上的精确性

### 6. 潜在的改进方向
考虑在 UI 中提供单位切换选项：
- 为高级用户提供二进制单位显示（MiB、GiB）
- 在设置中说明单位系统的选择
- 提供"精确模式"和"常规模式"切换

---

**创建者**: AI Assistant  
**解决者**: AI Assistant  
**解决时间**: 2025-11-05  
**总耗时**: < 10 分钟

