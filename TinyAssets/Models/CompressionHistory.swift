//
//  CompressionHistory.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation
import CryptoKit

/// 单个压缩记录（轻量级特征）
struct CompressedAssetRecord: Codable {
    let relativePath: String      // 相对于项目根目录的路径
    let fileSize: Int64           // 压缩后的文件大小
    let modificationDate: Date    // 文件修改时间
    let compressedDate: Date      // 压缩时间戳
    
    // MARK: - 初始化
    
    init(relativePath: String,
         fileSize: Int64,
         modificationDate: Date,
         compressedDate: Date = Date()) {
        self.relativePath = relativePath
        self.fileSize = fileSize
        self.modificationDate = modificationDate
        self.compressedDate = compressedDate
    }
    
    // MARK: - 验证方法
    
    /// 验证文件是否与记录匹配（检查是否被修改过）
    /// - Parameters:
    ///   - fileURL: 文件 URL
    ///   - projectRoot: 项目根目录
    /// - Returns: 是否匹配
    func matches(fileURL: URL, projectRoot: URL) -> Bool {
        // 验证相对路径
        let currentRelativePath = fileURL.path.replacingOccurrences(
            of: projectRoot.path + "/",
            with: ""
        )
        guard currentRelativePath == relativePath else {
            return false
        }
        
        // 获取当前文件信息
        guard let resourceValues = try? fileURL.resourceValues(forKeys: [
            .fileSizeKey,
            .contentModificationDateKey
        ]) else {
            return false
        }
        
        // 验证文件大小
        if let currentSize = resourceValues.fileSize,
           Int64(currentSize) != fileSize {
            return false
        }
        
        // 验证修改时间（允许1秒误差，因为文件系统时间精度问题）
        if let currentModDate = resourceValues.contentModificationDate {
            let timeDifference = abs(currentModDate.timeIntervalSince(modificationDate))
            if timeDifference > 1.0 {
                return false
            }
        }
        
        return true
    }
}

/// 项目级压缩历史
struct CompressionHistory: Codable {
    let projectPath: String                              // 项目根目录绝对路径
    var records: [String: CompressedAssetRecord]         // key = relativePath
    var lastUpdated: Date
    
    // MARK: - 初始化
    
    init(projectPath: String,
         records: [String: CompressedAssetRecord] = [:],
         lastUpdated: Date = Date()) {
        self.projectPath = projectPath
        self.records = records
        self.lastUpdated = lastUpdated
    }
    
    // MARK: - 统计属性
    
    /// 记录总数
    var totalRecords: Int {
        return records.count
    }
    
    /// 总节省空间（需要从外部计算，这里只是示例）
    var totalCompressedFiles: Int {
        return records.count
    }
    
    // MARK: - 操作方法
    
    /// 添加或更新记录
    mutating func addRecord(_ record: CompressedAssetRecord) {
        records[record.relativePath] = record
        lastUpdated = Date()
    }
    
    /// 移除记录
    mutating func removeRecord(relativePath: String) {
        records.removeValue(forKey: relativePath)
        lastUpdated = Date()
    }
    
    /// 清空所有记录
    mutating func clearAll() {
        records.removeAll()
        lastUpdated = Date()
    }
    
    /// 检查文件是否已记录
    func hasRecord(for relativePath: String) -> Bool {
        return records[relativePath] != nil
    }
    
    /// 获取记录
    func getRecord(for relativePath: String) -> CompressedAssetRecord? {
        return records[relativePath]
    }
}

// MARK: - 文件名生成

extension CompressionHistory {
    /// 根据项目路径生成文件名（使用 SHA256 hash）
    static func generateFileName(for projectPath: String) -> String {
        let data = Data(projectPath.utf8)
        let hash = SHA256.hash(data: data)
        let hashString = hash.compactMap { String(format: "%02x", $0) }.joined()
        return "\(hashString).json"
    }
    
    /// 获取当前项目的文件名
    var fileName: String {
        return Self.generateFileName(for: projectPath)
    }
}

// MARK: - 持久化扩展

extension CompressionHistory {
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
    static func load(from fileURL: URL) throws -> CompressionHistory {
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(CompressionHistory.self, from: data)
    }
    
    /// 删除持久化文件
    func delete(from directory: URL) throws {
        let fileURL = directory.appendingPathComponent(fileName)
        try FileManager.default.removeItem(at: fileURL)
    }
}

