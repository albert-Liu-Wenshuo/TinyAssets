# 调试文档索引

本目录包含所有已解决和待解决的技术问题文档。

---

## 📋 文档规范

### 命名格式
```
YYYY-MM-DD-问题简短描述.md
```

### 问题 ID 格式
```
DEBUG-XXX
```
- `XXX`: 三位数字，从 001 开始递增

### 严重程度分类
- 🔴 **Critical**: 导致应用崩溃或核心功能完全不可用
- 🟡 **High**: 影响重要功能，但不导致崩溃
- 🟠 **Medium**: 影响次要功能或用户体验
- 🟢 **Low**: 轻微问题，不影响使用

---

## 🗂️ 问题列表

### 已解决问题

#### DEBUG-001: NSCollectionView Cell 注册错误
- **日期**: 2025-11-05
- **严重程度**: 🔴 Critical
- **状态**: ✅ 已解决
- **文档**: [2025-11-05-nscollectionview-cell-registration.md](./2025-11-05-nscollectionview-cell-registration.md)
- **简述**: Cell 注册顺序错误导致应用崩溃
- **影响**: 无法显示网格视图
- **解决**: 调整注册顺序，在设置 dataSource 之前完成注册

#### DEBUG-002: 工具栏按钮 Target 为 nil
- **日期**: 2025-11-05
- **严重程度**: 🟡 High
- **状态**: ✅ 已解决
- **文档**: [2025-11-05-toolbar-button-target-nil.md](./2025-11-05-toolbar-button-target-nil.md)
- **简述**: 工具栏初始化顺序错误导致按钮 target 为 nil
- **影响**: 全选、取消全选、反选等批量操作功能失效
- **解决**: 调整初始化顺序，先创建 windowController 再创建工具栏

#### DEBUG-003: 二进制/十进制单位不一致
- **日期**: 2025-11-05
- **严重程度**: 🟡 High
- **状态**: ✅ 已解决
- **文档**: [2025-11-05-size-unit-mismatch.md](./2025-11-05-size-unit-mismatch.md)
- **简述**: 选择逻辑使用二进制单位（1024），显示使用十进制单位（1000），导致不一致
- **影响**: 按大小选择功能异常，显示为 1 MB 的文件没有被选中
- **解决**: 统一使用十进制单位（1 MB = 1,000,000 字节）

#### DEBUG-004: 压缩功能未实际替换文件
- **日期**: 2025-11-05
- **严重程度**: 🔴 Critical
- **状态**: ✅ 已解决
- **文档**: [2025-11-05-compression-not-replacing-files.md](./2025-11-05-compression-not-replacing-files.md)
- **简述**: CompressionEngine 只计算压缩大小但立即删除临时文件，没有实际替换原文件
- **影响**: 核心功能完全失效，文件不被压缩，事务历史显示 0 文件
- **解决**: 注入 TransactionManager 依赖，调用 replaceFile() 实际执行文件替换

---

## 📊 统计信息

### 按严重程度
- 🔴 Critical: 2 个（已解决: 2）
- 🟡 High: 2 个（已解决: 2）
- 🟠 Medium: 0 个
- 🟢 Low: 0 个

### 按状态
- ✅ 已解决: 4
- 🚧 进行中: 0
- ⏳ 待处理: 0

### 按类型
- UI 问题: 2
- 逻辑问题: 1
- 核心功能问题: 1
- 性能问题: 0
- 数据问题: 0
- 网络问题: 0
- 其他: 0

---

## 🔍 快速查找

### 按组件查找

#### UI 层
- [DEBUG-001](./2025-11-05-nscollectionview-cell-registration.md) - NSCollectionView Cell 注册
- [DEBUG-002](./2025-11-05-toolbar-button-target-nil.md) - 工具栏按钮 Target 问题

#### ViewModel 层
- [DEBUG-003](./2025-11-05-size-unit-mismatch.md) - 单位系统不一致

#### 服务层
- [DEBUG-004](./2025-11-05-compression-not-replacing-files.md) - CompressionEngine 未执行文件替换

#### 数据层
- 暂无

### 按文件查找

#### AssetGridView.swift
- [DEBUG-001](./2025-11-05-nscollectionview-cell-registration.md) - Cell 注册问题
- [DEBUG-002](./2025-11-05-toolbar-button-target-nil.md) - 工具栏初始化顺序问题

#### AssetViewModel.swift
- [DEBUG-003](./2025-11-05-size-unit-mismatch.md) - 按大小选择单位不一致

#### CompressionEngine.swift
- [DEBUG-004](./2025-11-05-compression-not-replacing-files.md) - 压缩后未替换文件

#### CompressionViewModel.swift
- [DEBUG-004](./2025-11-05-compression-not-replacing-files.md) - 未传入 TransactionManager 依赖

---

## 📝 创建新问题文档

### 模板
使用以下命令创建新问题文档：

```bash
cd TinyAssets/plans/debug
cp template.md YYYY-MM-DD-问题描述.md
```

### 必填字段
1. **问题 ID**: DEBUG-XXX
2. **日期**: YYYY-MM-DD
3. **严重程度**: 🔴/🟡/🟠/🟢
4. **状态**: ✅/🚧/⏳
5. **相关文件**: 受影响的文件列表
6. **问题描述**: 详细描述
7. **根本原因**: 技术分析
8. **解决方案**: 修复方法
9. **验证方法**: 测试步骤

---

## 🔗 相关文档

### 开发规范
- [.cursorrules](../../../.cursorrules) - 开发规范
- [architecture-guide.md](../guide/architecture-guide.md) - 架构指引

### 更新日志
- [changelog/README.md](../changelog/README.md) - 更新日志索引

### 技术文档
- [technical-spec.md](../technical-spec.md) - 技术规范
- [performance-guide.md](../performance-guide.md) - 性能指南

---

## 🤝 贡献指南

### 报告问题
1. 创建新的问题文档
2. 分配唯一的 DEBUG-ID
3. 详细描述问题和复现步骤
4. 更新本 README 的索引

### 解决问题
1. 在问题文档中记录解决方案
2. 更新状态为"已解决"
3. 在相关的 changelog 中引用
4. 更新 .cursorrules（如需要）

---

**维护者**: AI Assistant  
**最后更新**: 2025-11-05 19:00

