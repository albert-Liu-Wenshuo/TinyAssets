//
//  StatisticsData.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation

/// 统计数据模型
struct StatisticsData {
    // MARK: - 扫描统计
    
    var totalAssetsFound: Int = 0           // 扫描到的总资产数
    var scanningInProgress: Bool = false    // 是否正在扫描
    
    // MARK: - 选择统计
    
    var selectedCount: Int = 0              // 已选择的资产数
    var selectedTotalSize: Int64 = 0        // 已选择资产的总大小
    
    // MARK: - 压缩统计
    
    var compressingCount: Int = 0           // 正在压缩的资产数
    var completedCount: Int = 0             // 压缩完成的资产数
    var failedCount: Int = 0                // 压缩失败的资产数
    var totalSavings: Int64 = 0             // 总节省空间
    var compressionInProgress: Bool = false // 是否正在压缩
    
    // MARK: - 格式化属性
    
    /// 格式化的已选大小
    var formattedSelectedSize: String {
        return AssetItem.formatBytes(selectedTotalSize)
    }
    
    /// 格式化的总节省空间
    var formattedTotalSavings: String {
        return AssetItem.formatBytes(totalSavings)
    }
    
    /// 平均压缩率（百分比）
    var averageCompressionRatio: Double {
        guard selectedTotalSize > 0, totalSavings > 0 else { return 0 }
        return Double(totalSavings) / Double(selectedTotalSize) * 100.0
    }
    
    /// 格式化的平均压缩率
    var formattedCompressionRatio: String {
        return String(format: "%.1f%%", averageCompressionRatio)
    }
    
    /// 成功率（百分比）
    var successRate: Double {
        let totalProcessed = completedCount + failedCount
        guard totalProcessed > 0 else { return 0 }
        return Double(completedCount) / Double(totalProcessed) * 100.0
    }
    
    /// 格式化的成功率
    var formattedSuccessRate: String {
        return String(format: "%.1f%%", successRate)
    }
    
    // MARK: - 重置方法
    
    /// 重置扫描统计
    mutating func resetScanStatistics() {
        totalAssetsFound = 0
        scanningInProgress = false
    }
    
    /// 重置选择统计
    mutating func resetSelectionStatistics() {
        selectedCount = 0
        selectedTotalSize = 0
    }
    
    /// 重置压缩统计
    mutating func resetCompressionStatistics() {
        compressingCount = 0
        completedCount = 0
        failedCount = 0
        totalSavings = 0
        compressionInProgress = false
    }
    
    /// 重置所有统计
    mutating func resetAll() {
        resetScanStatistics()
        resetSelectionStatistics()
        resetCompressionStatistics()
    }
}

