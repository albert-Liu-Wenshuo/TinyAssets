//
//  PNGQuantWrapper.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation

/// pngquant 命令行工具包装器
actor PNGQuantWrapper {
    
    // MARK: - 配置

    private let qualityRange: String
    private let skipIfLarger: Bool
    private let minQuality: Int    // 最低质量保护
    private let maxCompressionRatio: Double  // 最大压缩率保护 (0.1 = 10%)

    // MARK: - 初始化

    init(qualityRange: String = "65-85",
         skipIfLarger: Bool = true,
         minQuality: Int = 85,            // 提高最低质量
         maxCompressionRatio: Double = 0.5) {  // 最多压缩到50%（更保守）
        self.qualityRange = qualityRange
        self.skipIfLarger = skipIfLarger
        self.minQuality = minQuality
        self.maxCompressionRatio = maxCompressionRatio
    }
    
    // MARK: - 公开方法
    
    /// 压缩 PNG 文件
    /// - Parameters:
    ///   - inputURL: 输入文件 URL
    ///   - outputURL: 输出文件 URL
    /// - Returns: 压缩后的文件大小
    func compress(input inputURL: URL, output outputURL: URL) async throws -> Int64 {
        // 获取原始文件大小
        let originalAttributes = try FileManager.default.attributesOfItem(atPath: inputURL.path)
        let originalSize = originalAttributes[.size] as? Int64 ?? 0

        print("🖼️ [PNGQuant] 开始压缩，原始大小: \(AssetItem.formatBytes(originalSize))")

        // 第一次尝试：使用标准参数
        let resultSize = try await compressWithQuality(
            inputURL: inputURL,
            outputURL: outputURL,
            qualityRange: qualityRange,
            originalSize: originalSize
        )

        // 检查压缩效果
        let compressionRatio = Double(resultSize) / Double(originalSize)

        print("📊 [PNGQuant] 压缩结果: \(AssetItem.formatBytes(resultSize)) (\(String(format: "%.1f%%", compressionRatio * 100)))")

        // 如果压缩过度，使用更保守的参数重新压缩
        if compressionRatio < maxCompressionRatio {
            print("⚠️ [PNGQuant] 检测到过度压缩 (压缩率 \(String(format: "%.1f%%", compressionRatio * 100)))，使用保守参数重试")

            // 删除过度压缩的结果
            try? FileManager.default.removeItem(at: outputURL)

            // 使用更保守的质量参数重新压缩
            let conservativeQuality = "\(minQuality)-95"  // 最低质量 + 高上限
            let conservativeSize = try await compressWithQuality(
                inputURL: inputURL,
                outputURL: outputURL,
                qualityRange: conservativeQuality,
                originalSize: originalSize
            )

            let newRatio = Double(conservativeSize) / Double(originalSize)

            // 如果仍然过度压缩（比如低于10%），使用极高品质或跳过
            if newRatio < 0.1 {
                print("🚨 [PNGQuant] 极端过度压缩检测 (压缩率 \(String(format: "%.1f%%", newRatio * 100)))，使用最大质量保护")

                // 删除结果，使用最大质量参数
                try? FileManager.default.removeItem(at: outputURL)

                let maxQualityRange = "95-100"  // 最高质量范围
                let maxQualitySize = try await compressWithQuality(
                    inputURL: inputURL,
                    outputURL: outputURL,
                    qualityRange: maxQualityRange,
                    originalSize: originalSize
                )

                let finalRatio = Double(maxQualitySize) / Double(originalSize)
                print("🛡️ [PNGQuant] 最大质量保护结果: \(AssetItem.formatBytes(maxQualitySize)) (\(String(format: "%.1f%%", finalRatio * 100)))")

                return maxQualitySize
            }

            print("✅ [PNGQuant] 保守压缩结果: \(AssetItem.formatBytes(conservativeSize)) (\(String(format: "%.1f%%", newRatio * 100)))")

            return conservativeSize
        }

        return resultSize
    }

    /// 使用指定质量范围压缩
    private func compressWithQuality(
        inputURL: URL,
        outputURL: URL,
        qualityRange: String,
        originalSize: Int64
    ) async throws -> Int64 {
        // 查找 pngquant 可执行文件
        let pngquantPath = try findPNGQuantExecutable()

        // 构建命令参数
        var arguments = [
            "--quality=\(qualityRange)",
            "--force",
            "--output", outputURL.path,
            inputURL.path
        ]

        if skipIfLarger {
            arguments.insert("--skip-if-larger", at: 0)
        }

        print("🔧 [PNGQuant] 执行命令: \(arguments.joined(separator: " "))")

        // 执行压缩
        let (output, error, exitCode) = try await executeProcess(
            executablePath: pngquantPath,
            arguments: arguments
        )

        // 检查执行结果
        guard exitCode == 0 || exitCode == 99 else {
            throw CompressionError.compressionFailed(
                "pngquant 失败: \(error.isEmpty ? output : error)"
            )
        }

        // 如果 exitCode == 99，表示压缩后更大，返回原始大小
        if exitCode == 99 {
            print("ℹ️ [PNGQuant] 压缩后文件更大，使用原始文件")
            try FileManager.default.copyItem(at: inputURL, to: outputURL)
            return originalSize
        }

        // 获取压缩后文件大小
        let attributes = try FileManager.default.attributesOfItem(atPath: outputURL.path)
        guard let fileSize = attributes[.size] as? Int64 else {
            throw CompressionError.invalidOutput
        }

        return fileSize
    }
    
    // MARK: - 私有方法
    
    /// 查找 pngquant 可执行文件
    private func findPNGQuantExecutable() throws -> String {
        print("🔍 [PNGQuant] 开始查找 pngquant 可执行文件...")
        
        // 1. 尝试从应用程序 Bundle Resources/Tools 中获取
        print("🔍 [PNGQuant] 检查 Bundle Resources/Tools...")
        if let resourcePath = Bundle.main.resourcePath {
            let toolPath = (resourcePath as NSString).appendingPathComponent("Tools/pngquant")
            print("🔎 [PNGQuant] 检查: \(toolPath)")
            if FileManager.default.fileExists(atPath: toolPath) {
                let readable = FileManager.default.isReadableFile(atPath: toolPath)
                let executable = FileManager.default.isExecutableFile(atPath: toolPath)
                print("   存在性: ✅, 可读: \(readable ? "✅" : "❌"), 可执行: \(executable ? "✅" : "❌")")
                if readable && executable {
                    print("✅ [PNGQuant] 在 Bundle/Resources/Tools 中找到: \(toolPath)")
                    return toolPath
                }
            }
        }
        
        // 2. 尝试从应用程序 Bundle 根目录获取
        print("🔍 [PNGQuant] 检查 Bundle 根目录...")
        if let bundlePath = Bundle.main.path(forResource: "pngquant", ofType: nil) {
            print("✅ [PNGQuant] 在 Bundle 中找到: \(bundlePath)")
            return bundlePath
        }
        print("❌ [PNGQuant] Bundle 中未找到")
        
        // 3. 尝试从系统路径获取
        print("🔍 [PNGQuant] 检查系统路径...")
        let systemPaths = [
            "/usr/local/bin/pngquant",
            "/opt/homebrew/bin/pngquant",
            "/usr/bin/pngquant"
        ]
        
        for path in systemPaths {
            print("🔎 [PNGQuant] 检查: \(path)")
            let exists = FileManager.default.fileExists(atPath: path)
            print("   存在性: \(exists ? "✅ 存在" : "❌ 不存在")")
            
            if exists {
                // 检查权限
                let readable = FileManager.default.isReadableFile(atPath: path)
                let executable = FileManager.default.isExecutableFile(atPath: path)
                print("   可读: \(readable ? "✅" : "❌"), 可执行: \(executable ? "✅" : "❌")")
                
                if readable && executable {
                    print("✅ [PNGQuant] 找到可用的 pngquant: \(path)")
                    return path
                } else {
                    print("⚠️ [PNGQuant] 文件存在但权限不足")
                }
            }
        }
        
        // 4. 尝试使用 which 命令查找
        print("🔍 [PNGQuant] 尝试使用 which 命令...")
        if let whichPath = try? executeWhich("pngquant") {
            print("✅ [PNGQuant] which 找到: \(whichPath)")
            return whichPath
        }
        print("❌ [PNGQuant] which 命令也未找到")
        
        print("❌ [PNGQuant] 所有查找方式都失败")
        throw CompressionError.toolNotFound
    }
    
    /// 使用 which 命令查找可执行文件
    private func executeWhich(_ command: String) throws -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/which")
        process.arguments = [command]
        
        let pipe = Pipe()
        process.standardOutput = pipe
        
        try process.run()
        process.waitUntilExit()
        
        guard process.terminationStatus == 0 else {
            return nil
        }
        
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let output = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        
        return output?.isEmpty == false ? output : nil
    }
    
    /// 执行外部进程
    private func executeProcess(
        executablePath: String,
        arguments: [String]
    ) async throws -> (output: String, error: String, exitCode: Int32) {
        print("🚀 [PNGQuant] 准备执行外部进程")
        print("   可执行文件: \(executablePath)")
        print("   参数: \(arguments.joined(separator: " "))")
        
        return try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executablePath)
            process.arguments = arguments
            
            let outputPipe = Pipe()
            let errorPipe = Pipe()
            
            process.standardOutput = outputPipe
            process.standardError = errorPipe
            
            process.terminationHandler = { process in
                let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
                let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                
                let output = String(data: outputData, encoding: .utf8) ?? ""
                let error = String(data: errorData, encoding: .utf8) ?? ""
                
                print("✅ [PNGQuant] 进程结束")
                print("   退出码: \(process.terminationStatus)")
                if !output.isEmpty {
                    print("   输出: \(output)")
                }
                if !error.isEmpty {
                    print("   错误: \(error)")
                }
                
                continuation.resume(returning: (output, error, process.terminationStatus))
            }
            
            do {
                try process.run()
                print("✅ [PNGQuant] Process 启动成功，PID: \(process.processIdentifier)")
            } catch {
                print("❌ [PNGQuant] Process 启动失败")
                print("   错误类型: \(type(of: error))")
                print("   错误描述: \(error.localizedDescription)")
                if let nsError = error as NSError? {
                    print("   错误域: \(nsError.domain)")
                    print("   错误码: \(nsError.code)")
                    print("   用户信息: \(nsError.userInfo)")
                }
                continuation.resume(throwing: error)
            }
        }
    }
}

