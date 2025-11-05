# 📚 TinyAssets 文档指南

> 快速访问项目所有文档的入口

---

## 🎯 核心文档

### 必读文档
1. **[README.md](./README.md)** - 项目简介和快速开始
2. **[.cursorrules](./.cursorrules)** - 开发规范（AI 和开发者必读）
3. **[文档中心](./TinyAssets/plans/README.md)** - 所有文档的索引

---

## 📂 文档结构

```
TinyAssets/
├── README.md                   # 项目简介
├── DOCUMENTATION.md             # 本文件 - 文档入口
├── .cursorrules                 # 开发规范
│
└── TinyAssets/plans/            # 文档中心
    ├── README.md                # 文档索引
    │
    ├── guide/                  # 开发指引
    │   ├── README.md            # 指引索引
    │   ├── architecture-guide.md
    │   ├── code-guide.md
    │   ├── file-guide.md
    │   └── workflow-guide.md
    │
    ├── debug/                  # 问题追踪
    │   ├── README.md            # 调试索引
    │   └── YYYY-MM-DD-*.md
    │
    ├── changelog/              # 版本历史
    │   ├── README.md            # 更新日志索引
    │   └── vX.Y.Z-*.md
    │
    └── *.md                    # 技术文档
```

---

## 🚀 快速导航

### 我想...

#### 了解项目
→ [PROJECT_INDEX.md](./PROJECT_INDEX.md)  
→ [技术规范](./TinyAssets/plans/technical-spec.md)  
→ [架构指引](./TinyAssets/plans/guide/architecture-guide.md)

#### 开始开发
→ [开发规范](./.cursorrules)  
→ [代码指引](./TinyAssets/plans/guide/code-guide.md)  
→ [文件指引](./TinyAssets/plans/guide/file-guide.md)

#### 解决问题
→ [调试索引](./TinyAssets/plans/debug/INDEX.md)  
→ [已知问题列表](./TinyAssets/plans/debug/INDEX.md#问题列表)

#### 查看更新
→ [更新日志索引](./TinyAssets/plans/changelog/INDEX.md)  
→ [当前版本](./TinyAssets/plans/changelog/v0.1.0-2025-11-05.md)

#### 优化性能
→ [性能指南](./TinyAssets/plans/performance-guide.md)  
→ [架构优化](./TinyAssets/plans/guide/architecture-guide.md#性能优化策略)

---

## 📖 文档类型说明

### 🎯 指引文档 (guide/)
- **目的**: 帮助理解项目架构和实现
- **受众**: 开发者、维护者
- **更新频率**: 架构变更时

### 🐛 调试文档 (debug/)
- **目的**: 记录问题和解决方案
- **受众**: 所有人
- **更新频率**: 发现/解决问题时
- **格式**: DEBUG-XXX

### 📝 更新日志 (changelog/)
- **目的**: 追踪版本变更
- **受众**: 所有人
- **更新频率**: 每个版本
- **格式**: vX.Y.Z

### 📊 技术文档
- **目的**: 深入技术细节
- **受众**: 开发者、架构师
- **更新频率**: 技术决策变更时

---

## 🔗 文档关联系统

### 问题追踪链路
```
问题发现
  ↓
创建 DEBUG-XXX 文档
  ↓
在 changelog 中引用
  ↓
更新 .cursorrules（如需要）
  ↓
更新相关 guide（如需要）
```

### 功能开发链路
```
新功能开发
  ↓
在 changelog 中记录
  ↓
更新相关 guide
  ↓
更新 technical-spec
  ↓
提供使用示例
```

---

## ⚠️ 重要规范

### 文档创建规则
1. ✅ 所有文档必须在 `TinyAssets/plans/` 下
2. ✅ 必须使用标准模板
3. ✅ 必须更新相关索引
4. ✅ 必须关联相关文档

### 禁止行为
1. ❌ 在根目录创建零散文档
2. ❌ 使用不规范的命名
3. ❌ 缺少文档关联
4. ❌ 不更新索引

详见 [.cursorrules](./.cursorrules#文档组织规范)

---

## 📊 文档质量保证

### 每个文档必须包含
- [ ] 唯一标识符
- [ ] 日期时间戳
- [ ] 状态标识
- [ ] 相关文件列表
- [ ] 详细描述
- [ ] 相关链接

### 索引文件必须包含
- [ ] 完整的文档列表
- [ ] 快速查找功能
- [ ] 统计信息
- [ ] 使用说明

---

## 🎓 学习路径

### 新手入门
1. [PROJECT_INDEX.md](./PROJECT_INDEX.md) - 了解项目
2. [.cursorrules](./.cursorrules) - 学习规范
3. [架构指引](./TinyAssets/plans/guide/architecture-guide.md) - 理解架构
4. [文件指引](./TinyAssets/plans/guide/file-guide.md) - 熟悉结构

### 进阶开发
1. [代码指引](./TinyAssets/plans/guide/code-guide.md) - 深入实现
2. [流程指引](./TinyAssets/plans/guide/workflow-guide.md) - 理解流程
3. [技术规范](./TinyAssets/plans/technical-spec.md) - 掌握细节
4. [性能指南](./TinyAssets/plans/performance-guide.md) - 优化技巧

### 问题解决
1. [调试索引](./TinyAssets/plans/debug/INDEX.md) - 查找问题
2. [问题文档](./TinyAssets/plans/debug/) - 学习解决方案
3. [更新日志](./TinyAssets/plans/changelog/) - 了解变更

---

## 🔍 搜索技巧

### 按关键词搜索
```bash
# 在所有文档中搜索
grep -r "关键词" TinyAssets/plans/

# 在特定类型文档中搜索
grep -r "关键词" TinyAssets/plans/debug/
```

### 按 ID 查找
```bash
# 查找 DEBUG-001
grep -r "DEBUG-001" TinyAssets/plans/
```

### 按日期查找
```bash
# 查找 2025-11-05 的文档
find TinyAssets/plans/ -name "*2025-11-05*"
```

---

## 📮 获取帮助

### 查找顺序
1. 搜索 [调试文档](./TinyAssets/plans/debug/INDEX.md)
2. 查看 [指引文档](./TinyAssets/plans/guide/INDEX.md)
3. 阅读 [开发规范](./.cursorrules)
4. 参考 [技术规范](./TinyAssets/plans/technical-spec.md)

---

## 🎯 下一步

- 📖 阅读 [PROJECT_INDEX.md](./PROJECT_INDEX.md) 了解项目
- 🔧 查看 [.cursorrules](./.cursorrules) 学习规范
- 📚 访问 [文档中心](./TinyAssets/plans/INDEX.md) 浏览所有文档

---

**文档版本**: v1.0  
**最后更新**: 2025-11-05  
**维护者**: AI Assistant

