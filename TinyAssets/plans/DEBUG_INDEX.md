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

---

## 📊 统计信息

### 按严重程度
- 🔴 Critical: 1 个（已解决: 1）
- 🟡 High: 0 个
- 🟠 Medium: 0 个
- 🟢 Low: 0 个

### 按状态
- ✅ 已解决: 1
- 🚧 进行中: 0
- ⏳ 待处理: 0

### 按类型
- UI 问题: 1
- 性能问题: 0
- 数据问题: 0
- 网络问题: 0
- 其他: 0

---

## 🔍 快速查找

### 按组件查找

#### UI 层
- [DEBUG-001](./2025-11-05-nscollectionview-cell-registration.md) - NSCollectionView Cell 注册

#### 服务层
- 暂无

#### 数据层
- 暂无

### 按文件查找

#### AssetGridView.swift
- [DEBUG-001](./2025-11-05-nscollectionview-cell-registration.md) - Cell 注册问题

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
**最后更新**: 2025-11-05

