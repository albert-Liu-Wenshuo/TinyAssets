//
//  TransactionLog.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation

/// 回滚状态枚举
enum RollbackStatus: String, Codable {
    case pending   // 等待用户确认
    case applied   // 已应用（替换完成）
    case reverted  // 已回滚
}

/// 单个文件操作记录
struct FileOperation: Codable, Identifiable {
    let id: UUID
    let originalPath: URL          // 原始文件路径
    let backupPath: URL            // 备份文件路径
    let originalSize: Int64        // 原始文件大小
    let compressedSize: Int64      // 压缩后文件大小
    var rollbackStatus: RollbackStatus  // 回滚状态
    let timestamp: Date            // 操作时间戳
    
    // MARK: - 初始化
    
    init(id: UUID = UUID(),
         originalPath: URL,
         backupPath: URL,
         originalSize: Int64,
         compressedSize: Int64,
         rollbackStatus: RollbackStatus = .pending,
         timestamp: Date = Date()) {
        self.id = id
        self.originalPath = originalPath
        self.backupPath = backupPath
        self.originalSize = originalSize
        self.compressedSize = compressedSize
        self.rollbackStatus = rollbackStatus
        self.timestamp = timestamp
    }
    
    // MARK: - 计算属性
    
    /// 节省的字节数
    var savedBytes: Int64 {
        return originalSize - compressedSize
    }
    
    /// 压缩率（百分比）
    var compressionRatio: Double {
        guard originalSize > 0 else { return 0 }
        return Double(savedBytes) / Double(originalSize) * 100.0
    }
    
    /// 格式化的节省空间
    var formattedSavings: String {
        return AssetItem.formatBytes(savedBytes)
    }
}

/// 事务日志
struct TransactionLog: Codable, Identifiable, Hashable {
    let id: UUID                   // 等同于 transactionID
    let timestamp: Date            // 事务创建时间
    var entries: [FileOperation]   // 文件操作列表
    
    // MARK: - 初始化
    
    init(id: UUID = UUID(),
         timestamp: Date = Date(),
         entries: [FileOperation] = []) {
        self.id = id
        self.timestamp = timestamp
        self.entries = entries
    }
    
    // MARK: - 计算属性
    
    /// 事务 ID（为了兼容性）
    var transactionID: UUID {
        return id
    }
    
    /// 总节省空间
    var totalSavings: Int64 {
        return entries.reduce(0) { $0 + $1.savedBytes }
    }
    
    /// 格式化的总节省空间
    var formattedTotalSavings: String {
        return AssetItem.formatBytes(totalSavings)
    }
    
    /// 已应用的操作数量
    var appliedCount: Int {
        return entries.filter { $0.rollbackStatus == .applied }.count
    }
    
    /// 已回滚的操作数量
    var revertedCount: Int {
        return entries.filter { $0.rollbackStatus == .reverted }.count
    }
    
    /// 等待中的操作数量
    var pendingCount: Int {
        return entries.filter { $0.rollbackStatus == .pending }.count
    }
    
    /// 是否可以回滚
    var canRevert: Bool {
        return appliedCount > 0
    }
    
    // MARK: - 方法
    
    /// 添加文件操作
    mutating func addOperation(_ operation: FileOperation) {
        entries.append(operation)
    }
    
    /// 标记所有操作为已应用
    mutating func markAllAsApplied() {
        for i in entries.indices where entries[i].rollbackStatus == .pending {
            entries[i].rollbackStatus = .applied
        }
    }
    
    /// 标记所有操作为已回滚
    mutating func markAllAsReverted() {
        for i in entries.indices where entries[i].rollbackStatus == .applied {
            entries[i].rollbackStatus = .reverted
        }
    }
    
    /// 标记特定操作为已回滚
    mutating func markAsReverted(operationID: UUID) {
        if let index = entries.firstIndex(where: { $0.id == operationID }) {
            entries[index].rollbackStatus = .reverted
        }
    }
}

// MARK: - 事务日志管理扩展

extension TransactionLog {
    /// 文件名（用于持久化）
    var fileName: String {
        return "transaction_\(id.uuidString).json"
    }
    
    /// 保存到磁盘
    func save(to directory: URL) throws {
        let fileURL = directory.appendingPathComponent(fileName)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(self)
        try data.write(to: fileURL, options: .atomic)
    }
    
    /// 从磁盘加载
    static func load(from fileURL: URL) throws -> TransactionLog {
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(TransactionLog.self, from: data)
    }
    
    /// 删除持久化文件
    func delete(from directory: URL) throws {
        let fileURL = directory.appendingPathComponent(fileName)
        try FileManager.default.removeItem(at: fileURL)
    }

    // MARK: - Hashable

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: TransactionLog, rhs: TransactionLog) -> Bool {
        return lhs.id == rhs.id
    }
}

