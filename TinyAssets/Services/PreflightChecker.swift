//
//  PreflightChecker.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation

/// 预检查结果
struct PreflightResult {
    let canCompress: Bool
    let reason: String?
    let toolStatus: ToolStatus
    
    struct ToolStatus {
        let pngquantAvailable: Bool
        let cjpegAvailable: Bool
        let pngquantPath: String?
        let cjpegPath: String?
    }
    
    /// 成功结果
    static func success(toolStatus: ToolStatus) -> PreflightResult {
        return PreflightResult(
            canCompress: true,
            reason: nil,
            toolStatus: toolStatus
        )
    }
    
    /// 失败结果
    static func failure(reason: String, toolStatus: ToolStatus) -> PreflightResult {
        return PreflightResult(
            canCompress: false,
            reason: reason,
            toolStatus: toolStatus
        )
    }
}

/// 压缩工具安装指引
struct ToolInstallationGuide {
    let toolName: String
    let installCommand: String
    let description: String
    
    static let pngquant = ToolInstallationGuide(
        toolName: "pngquant",
        installCommand: "brew install pngquant",
        description: "PNG 图像压缩工具，可减少 50-80% 文件大小"
    )
    
    static let mozjpeg = ToolInstallationGuide(
        toolName: "mozjpeg",
        installCommand: "brew install mozjpeg",
        description: "JPEG 图像优化工具，提供更好的压缩效果"
    )
}

/// 预检查器 - 在压缩前验证所有必要条件
actor PreflightChecker {
    
    // MARK: - 单例
    
    static let shared = PreflightChecker()
    
    // MARK: - 缓存
    
    private var cachedToolStatus: PreflightResult.ToolStatus?
    private var lastCheckTime: Date?
    private let cacheValidityDuration: TimeInterval = 60 // 1 分钟缓存
    
    // MARK: - 公开方法
    
    /// 执行压缩前的预检查
    /// - Parameter assets: 要压缩的资产列表
    /// - Returns: 预检查结果
    func performPreflightCheck(assets: [AssetItem]) async -> PreflightResult {
        print("🔍 开始预检查...")
        
        // 1. 检查是否有选中的资产
        let selectedAssets = assets.filter { $0.isSelected }
        guard !selectedAssets.isEmpty else {
            print("❌ 预检查失败：没有选中任何资产")
            return .failure(
                reason: "请先选择要压缩的图像文件",
                toolStatus: await getToolStatus()
            )
        }
        
        // 2. 检查是否有支持的格式
        let hasPNG = selectedAssets.contains { $0.isPNG }
        let hasJPEG = selectedAssets.contains { $0.isJPEG }
        let hasUnsupported = selectedAssets.contains { !$0.isPNG && !$0.isJPEG }
        
        if hasUnsupported && !hasPNG && !hasJPEG {
            print("❌ 预检查失败：没有支持的格式")
            let unsupportedFormats = Set(selectedAssets.map { $0.fileExtension }).sorted()
            return .failure(
                reason: "选中的文件格式不支持：\(unsupportedFormats.joined(separator: ", "))\n仅支持 PNG 和 JPEG 格式",
                toolStatus: await getToolStatus()
            )
        }
        
        // 3. 检查压缩工具是否可用
        let toolStatus = await getToolStatus()
        
        var missingTools: [String] = []
        if hasPNG && !toolStatus.pngquantAvailable {
            missingTools.append("pngquant (PNG 压缩)")
        }
        if hasJPEG && !toolStatus.cjpegAvailable {
            missingTools.append("mozjpeg (JPEG 压缩)")
        }
        
        if !missingTools.isEmpty {
            print("❌ 预检查失败：缺少压缩工具")
            return .failure(
                reason: "缺少必要的压缩工具：\n\(missingTools.joined(separator: "\n"))\n\n请点击「安装指引」了解如何安装",
                toolStatus: toolStatus
            )
        }
        
        // 4. 所有检查通过
        print("✅ 预检查通过")
        print("   - 选中资产：\(selectedAssets.count) 个")
        print("   - PNG 文件：\(selectedAssets.filter { $0.isPNG }.count) 个")
        print("   - JPEG 文件：\(selectedAssets.filter { $0.isJPEG }.count) 个")
        print("   - pngquant: \(toolStatus.pngquantPath ?? "N/A")")
        print("   - cjpeg: \(toolStatus.cjpegPath ?? "N/A")")
        
        return .success(toolStatus: toolStatus)
    }
    
    /// 获取工具状态（带缓存）
    func getToolStatus(forceRefresh: Bool = false) async -> PreflightResult.ToolStatus {
        // 检查缓存是否有效
        if !forceRefresh,
           let cached = cachedToolStatus,
           let lastCheck = lastCheckTime,
           Date().timeIntervalSince(lastCheck) < cacheValidityDuration {
            return cached
        }
        
        // 重新检测
        let status = PreflightResult.ToolStatus(
            pngquantAvailable: await checkToolAvailability("pngquant") != nil,
            cjpegAvailable: await checkToolAvailability("cjpeg") != nil,
            pngquantPath: await checkToolAvailability("pngquant"),
            cjpegPath: await checkToolAvailability("cjpeg")
        )
        
        // 更新缓存
        cachedToolStatus = status
        lastCheckTime = Date()
        
        return status
    }
    
    /// 清除缓存（用于工具安装后刷新）
    func clearCache() {
        cachedToolStatus = nil
        lastCheckTime = nil
    }
    
    // MARK: - 私有方法
    
    /// 检查工具是否可用
    private func checkToolAvailability(_ toolName: String) async -> String? {
        // 1. 检查 Bundle
        if let bundlePath = Bundle.main.path(forResource: toolName, ofType: nil),
           FileManager.default.fileExists(atPath: bundlePath) {
            return bundlePath
        }
        
        // 2. 检查常见路径
        let commonPaths: [String]
        switch toolName {
        case "pngquant":
            commonPaths = [
                "/usr/local/bin/pngquant",
                "/opt/homebrew/bin/pngquant",
                "/usr/bin/pngquant"
            ]
        case "cjpeg":
            commonPaths = [
                "/usr/local/bin/cjpeg",
                "/opt/homebrew/bin/cjpeg",
                "/usr/bin/cjpeg",
                "/opt/mozjpeg/bin/cjpeg"
            ]
        default:
            commonPaths = []
        }
        
        for path in commonPaths {
            if FileManager.default.fileExists(atPath: path) {
                return path
            }
        }
        
        // 3. 使用 which 命令
        return await executeWhich(toolName)
    }
    
    /// 执行 which 命令
    private func executeWhich(_ command: String) async -> String? {
        return await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/which")
            process.arguments = [command]
            
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe() // 忽略错误输出
            
            process.terminationHandler = { process in
                guard process.terminationStatus == 0 else {
                    continuation.resume(returning: nil)
                    return
                }
                
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let output = String(data: data, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                
                continuation.resume(returning: output?.isEmpty == false ? output : nil)
            }
            
            do {
                try process.run()
            } catch {
                continuation.resume(returning: nil)
            }
        }
    }
}

