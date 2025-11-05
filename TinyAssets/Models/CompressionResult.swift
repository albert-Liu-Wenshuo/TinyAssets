//
//  CompressionResult.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation

/// 压缩结果
struct CompressionResult {
    let assetID: UUID              // 资产 ID
    let success: Bool              // 是否成功
    let originalSize: Int64        // 原始大小
    let compressedSize: Int64      // 压缩后大小
    let error: Error?              // 错误信息
    let duration: TimeInterval     // 压缩耗时
    
    // MARK: - 初始化
    
    init(assetID: UUID,
         success: Bool,
         originalSize: Int64,
         compressedSize: Int64,
         error: Error? = nil,
         duration: TimeInterval) {
        self.assetID = assetID
        self.success = success
        self.originalSize = originalSize
        self.compressedSize = compressedSize
        self.error = error
        self.duration = duration
    }
    
    // MARK: - 便利初始化（成功）
    
    static func success(assetID: UUID,
                       originalSize: Int64,
                       compressedSize: Int64,
                       duration: TimeInterval) -> CompressionResult {
        return CompressionResult(
            assetID: assetID,
            success: true,
            originalSize: originalSize,
            compressedSize: compressedSize,
            error: nil,
            duration: duration
        )
    }
    
    // MARK: - 便利初始化（失败）
    
    static func failure(assetID: UUID,
                       originalSize: Int64,
                       error: Error,
                       duration: TimeInterval) -> CompressionResult {
        return CompressionResult(
            assetID: assetID,
            success: false,
            originalSize: originalSize,
            compressedSize: originalSize, // 失败时大小不变
            error: error,
            duration: duration
        )
    }
    
    // MARK: - 计算属性
    
    /// 节省的字节数
    var savedBytes: Int64 {
        return originalSize - compressedSize
    }
    
    /// 压缩率（百分比）- 剩余大小占原始大小的百分比
    var compressionRatio: Double {
        guard originalSize > 0, success else { return 0 }
        return Double(compressedSize) / Double(originalSize) * 100.0
    }

    /// 节省率（百分比）- 节省了多少百分比的空间
    var savingsRatio: Double {
        guard originalSize > 0, success else { return 0 }
        return Double(savedBytes) / Double(originalSize) * 100.0
    }
    
    /// 格式化的节省空间
    var formattedSavings: String {
        return AssetItem.formatBytes(savedBytes)
    }
    
    /// 格式化的压缩率
    var formattedCompressionRatio: String {
        return String(format: "%.1f%%", compressionRatio)
    }
    
    /// 格式化的耗时
    var formattedDuration: String {
        return String(format: "%.2fs", duration)
    }
    
    /// 错误描述
    var errorDescription: String? {
        return error?.localizedDescription
    }
}

// MARK: - 批量结果扩展

extension Array where Element == CompressionResult {
    /// 成功的结果
    var successful: [CompressionResult] {
        return filter { $0.success }
    }
    
    /// 失败的结果
    var failed: [CompressionResult] {
        return filter { !$0.success }
    }
    
    /// 总节省空间
    var totalSavings: Int64 {
        return successful.reduce(0) { $0 + $1.savedBytes }
    }
    
    /// 平均压缩率
    var averageCompressionRatio: Double {
        let successfulResults = successful
        guard !successfulResults.isEmpty else { return 0 }
        let totalRatio = successfulResults.reduce(0.0) { $0 + $1.compressionRatio }
        return totalRatio / Double(successfulResults.count)
    }
    
    /// 总耗时
    var totalDuration: TimeInterval {
        return reduce(0) { $0 + $1.duration }
    }
    
    /// 平均耗时
    var averageDuration: TimeInterval {
        guard !isEmpty else { return 0 }
        return totalDuration / Double(count)
    }
    
    /// 吞吐量（MB/s）
    var throughput: Double {
        guard totalDuration > 0 else { return 0 }
        let totalMB = Double(successful.reduce(0) { $0 + $1.originalSize }) / (1024 * 1024)
        return totalMB / totalDuration
    }
}

