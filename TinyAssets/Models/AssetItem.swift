//
//  AssetItem.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation

/// 资产状态枚举
enum AssetStatus: String, Codable {
    case indexed      // 已扫描到
    case selected     // 用户已选择
    case compressing  // 正在压缩
    case completed    // 压缩完成
    case failed       // 压缩失败
    case reverted     // 已回滚
}

/// 核心资产数据模型
struct AssetItem: Identifiable, Codable, Hashable {
    let id: UUID
    let url: URL
    let logicalSize: Int64        // fileSize（逻辑大小）
    let allocatedSize: Int64      // totalFileAllocatedSize（物理分配大小）
    var fileSizeDelta: Int64      // 压缩后节省的字节数
    var isSelected: Bool          // 用户勾选状态
    var status: AssetStatus       // 当前状态
    
    // MARK: - 初始化
    
    init(id: UUID = UUID(),
         url: URL,
         logicalSize: Int64,
         allocatedSize: Int64,
         fileSizeDelta: Int64 = 0,
         isSelected: Bool = false,
         status: AssetStatus = .indexed) {
        self.id = id
        self.url = url
        self.logicalSize = logicalSize
        self.allocatedSize = allocatedSize
        self.fileSizeDelta = fileSizeDelta
        self.isSelected = isSelected
        self.status = status
    }
    
    // MARK: - 计算属性
    
    /// 压缩率（百分比）
    var compressionRatio: Double {
        guard fileSizeDelta > 0 else { return 0 }
        return Double(fileSizeDelta) / Double(allocatedSize) * 100.0
    }
    
    /// 压缩后的大小
    var compressedSize: Int64 {
        return allocatedSize - fileSizeDelta
    }
    
    /// 文件名
    var fileName: String {
        return url.lastPathComponent
    }
    
    /// 文件扩展名
    var fileExtension: String {
        return url.pathExtension.lowercased()
    }
    
    /// 是否为 PNG 格式
    var isPNG: Bool {
        return fileExtension == "png"
    }
    
    /// 是否为 JPEG 格式
    var isJPEG: Bool {
        return ["jpg", "jpeg"].contains(fileExtension)
    }
    
    /// 是否为 HEIC 格式
    var isHEIC: Bool {
        return fileExtension == "heic"
    }
    
    // MARK: - 格式化方法
    
    /// 格式化文件大小
    static func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        return formatter.string(fromByteCount: bytes)
    }
    
    /// 格式化的逻辑大小
    var formattedLogicalSize: String {
        return Self.formatBytes(logicalSize)
    }
    
    /// 格式化的物理大小
    var formattedAllocatedSize: String {
        return Self.formatBytes(allocatedSize)
    }
    
    /// 格式化的节省空间
    var formattedSavings: String {
        return Self.formatBytes(fileSizeDelta)
    }
    
    // MARK: - Hashable
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: AssetItem, rhs: AssetItem) -> Bool {
        return lhs.id == rhs.id
    }
}

// MARK: - 扩展：批量操作

extension Array where Element == AssetItem {
    /// 总逻辑大小
    var totalLogicalSize: Int64 {
        return reduce(0) { $0 + $1.logicalSize }
    }
    
    /// 总物理大小
    var totalAllocatedSize: Int64 {
        return reduce(0) { $0 + $1.allocatedSize }
    }
    
    /// 总节省空间
    var totalSavings: Int64 {
        return reduce(0) { $0 + $1.fileSizeDelta }
    }
    
    /// 已选择的资产
    var selected: [AssetItem] {
        return filter { $0.isSelected }
    }
    
    /// 已选择资产的总大小
    var selectedTotalSize: Int64 {
        return selected.totalAllocatedSize
    }
    
    /// 压缩完成的资产
    var completed: [AssetItem] {
        return filter { $0.status == .completed }
    }
    
    /// 压缩失败的资产
    var failed: [AssetItem] {
        return filter { $0.status == .failed }
    }
}

