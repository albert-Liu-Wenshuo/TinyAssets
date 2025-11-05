# TinyAssets 项目文档中心

欢迎来到 TinyAssets 项目文档中心。本目录包含所有项目相关的文档。

---

## 📚 文档导航

### 🎯 快速开始
- [项目 README](../../README.md) - 项目简介和使用指南
- [开发规范](.cursorrules) - 必读的开发规范
- [技术规范](./technical-spec.md) - 技术架构和设计决策

### 📖 开发指引
完整的开发指引文档，帮助理解项目架构和实现：

- [指引索引](./guide/README.md) - 所有指引文档的入口
- [架构指引](./guide/architecture-guide.md) - 系统架构设计
- [代码指引](./guide/code-guide.md) - 核心代码实现
- [文件指引](./guide/file-guide.md) - 文件结构和职责
- [流程指引](./guide/workflow-guide.md) - 功能流程说明

### 🐛 调试文档
所有已知问题和解决方案：

- [调试索引](./debug/README.md) - 问题文档索引
- [DEBUG-001](./debug/2025-11-05-nscollectionview-cell-registration.md) - NSCollectionView Cell 注册错误

### 📝 更新日志
版本历史和变更记录：

- [更新日志索引](./changelog/README.md) - 所有版本的入口
- [v0.1.0](./changelog/v0.1.0-2025-11-05.md) - 当前版本详情

### 📊 技术文档
深入的技术分析和指南：

- [技术规范](./technical-spec.md) - 完整的技术规范
- [性能指南](./performance-guide.md) - 性能优化和分析
- [实施总结](./implementation-summary.md) - 项目实施总结

---

## 🔍 快速查找

### 按主题查找

#### 架构相关
- [系统架构](./guide/architecture-guide.md#架构概览)
- [并发模型](./guide/architecture-guide.md#并发架构)
- [数据流向](./guide/architecture-guide.md#数据流向)

#### 功能实现
- [文件扫描](./guide/code-guide.md#扫描引擎)
- [压缩引擎](./guide/code-guide.md#压缩引擎)
- [事务管理](./guide/code-guide.md#事务管理)
- [UI 组件](./guide/code-guide.md#ui-组件)

#### 问题解决
- [调试索引](./debug/README.md) - 按严重程度、组件、文件查找
- [常见问题](./debug/README.md#快速查找)

#### 版本信息
- [当前版本](./changelog/v0.1.0-2025-11-05.md)
- [版本历史](./changelog/README.md#版本历史)
- [发布计划](./changelog/README.md#发布计划)

---

## 📂 文档结构

```
TinyAssets/plans/
├── README.md                    # 本文件 - 文档中心入口
│
├── guide/                       # 开发指引文档
│   ├── README.md               # 指引索引
│   ├── architecture-guide.md   # 架构指引
│   ├── code-guide.md           # 代码指引
│   ├── file-guide.md           # 文件指引
│   └── workflow-guide.md       # 流程指引
│
├── debug/                       # 调试和问题文档
│   ├── README.md               # 问题索引
│   └── YYYY-MM-DD-*.md         # 具体问题文档
│
├── changelog/                   # 版本更新日志
│   ├── README.md               # 版本索引
│   └── vX.Y.Z-YYYY-MM-DD.md   # 版本详情
│
├── technical-spec.md            # 技术规范
├── performance-guide.md         # 性能指南
├── implementation-summary.md    # 实施总结
└── idea.md                      # 原始技术蓝图
```

---

## 🔗 文档关联系统

### 问题追踪
每个问题都有唯一的 `DEBUG-ID`，可以在以下位置找到关联：

1. **问题文档**: `debug/YYYY-MM-DD-*.md`
2. **更新日志**: `changelog/vX.Y.Z-*.md`
3. **开发规范**: `.cursorrules`（如有相关规范更新）
4. **指引文档**: `guide/*.md`（如有架构或代码变更）

### 功能追踪
每个新功能都会在以下位置记录：

1. **更新日志**: `changelog/vX.Y.Z-*.md` - 功能详情
2. **指引文档**: `guide/*.md` - 使用说明
3. **技术规范**: `technical-spec.md` - 技术细节
4. **代码实现**: 相关源文件

---

## 📝 文档规范

### 创建新文档
请遵循 [.cursorrules](../../.cursorrules#文档组织规范) 中的文档组织规范。

### 文档模板
- [调试文档模板](../../.cursorrules#调试文档模板)
- [Changelog 模板](../../.cursorrules#changelog-模板)

### 命名规范
- 调试文档: `YYYY-MM-DD-问题简短描述.md`
- 更新日志: `vX.Y.Z-YYYY-MM-DD.md`
- 指引文档: `主题-guide.md`

---

## 🎯 使用场景

### 场景 1: 我想了解项目架构
1. 阅读 [架构指引](./guide/architecture-guide.md)
2. 查看 [技术规范](./technical-spec.md)
3. 参考 [文件指引](./guide/file-guide.md)

### 场景 2: 我遇到了一个问题
1. 查看 [调试索引](./debug/README.md)
2. 搜索相关的 DEBUG-ID
3. 查看问题文档中的解决方案

### 场景 3: 我想添加新功能
1. 阅读 [开发规范](../../.cursorrules)
2. 参考 [代码指引](./guide/code-guide.md)
3. 查看 [流程指引](./guide/workflow-guide.md)
4. 在 [更新日志](./changelog/) 中记录

### 场景 4: 我想了解某个版本的变更
1. 查看 [更新日志索引](./changelog/README.md)
2. 找到对应的版本文档
3. 查看详细的变更记录

### 场景 5: 我想优化性能
1. 阅读 [性能指南](./performance-guide.md)
2. 参考 [架构指引](./guide/architecture-guide.md#性能优化策略)
3. 使用 Xcode Instruments 分析

---

## 🤝 贡献指南

### 更新文档
1. 遵循文档规范
2. 更新相关索引
3. 验证所有链接
4. 提交完整的变更

### 报告问题
1. 创建问题文档（使用模板）
2. 分配 DEBUG-ID
3. 更新调试索引
4. 关联到 changelog

### 添加功能
1. 更新 changelog
2. 更新相关指引
3. 更新技术规范
4. 提供使用示例

---

## 📊 文档统计

### 当前统计
- 指引文档: 5 个
- 调试文档: 1 个
- 版本日志: 1 个
- 技术文档: 3 个
- 总计: 10+ 个文档

### 文档覆盖率
- ✅ 架构设计: 100%
- ✅ 代码实现: 100%
- ✅ 功能流程: 100%
- ✅ 问题追踪: 100%
- ⏳ 性能测试: 待完成
- ⏳ 单元测试: 待完成

---

## 🔗 外部资源

### Apple 官方文档
- [Swift Documentation](https://swift.org/documentation/)
- [SwiftUI](https://developer.apple.com/documentation/swiftui)
- [AppKit](https://developer.apple.com/documentation/appkit)
- [Concurrency](https://docs.swift.org/swift-book/LanguageGuide/Concurrency.html)

### 工具文档
- [pngquant](https://pngquant.org/)
- [MozJPEG](https://github.com/mozilla/mozjpeg)

### 项目管理
- [Semantic Versioning](https://semver.org/lang/zh-CN/)
- [Keep a Changelog](https://keepachangelog.com/zh-CN/1.0.0/)

---

## 📮 联系方式

如有文档相关问题或建议，请：
1. 查看相关的指引文档
2. 搜索调试文档
3. 参考开发规范

---

**维护者**: AI Assistant  
**最后更新**: 2025-11-05  
**文档版本**: v1.0

