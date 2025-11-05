//
//  MozJPEGWrapper.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import Foundation

/// MozJPEG 命令行工具包装器
actor MozJPEGWrapper {
    
    // MARK: - 配置

    private let quality: Int
    private let progressive: Bool
    private let maxCompressionRatio: Double  // 最大压缩率保护 (0.3 = 30%)

    // MARK: - 初始化

    init(quality: Int = 80, progressive: Bool = true, maxCompressionRatio: Double = 0.5) {
        self.quality = quality
        self.progressive = progressive
        self.maxCompressionRatio = maxCompressionRatio
    }
    
    // MARK: - 公开方法
    
    /// 压缩 JPEG 文件
    /// - Parameters:
    ///   - inputURL: 输入文件 URL
    ///   - outputURL: 输出文件 URL
    /// - Returns: 压缩后的文件大小
    func compress(input inputURL: URL, output outputURL: URL) async throws -> Int64 {
        // 获取原始文件大小
        let originalAttributes = try FileManager.default.attributesOfItem(atPath: inputURL.path)
        let originalSize = originalAttributes[.size] as? Int64 ?? 0

        print("🖼️ [MozJPEG] 开始压缩，原始大小: \(AssetItem.formatBytes(originalSize))")

        // 第一次尝试：使用标准质量
        let resultSize = try await compressWithQuality(
            inputURL: inputURL,
            outputURL: outputURL,
            quality: quality,
            originalSize: originalSize
        )

        // 检查压缩效果
        let compressionRatio = Double(resultSize) / Double(originalSize)

        print("📊 [MozJPEG] 压缩结果: \(AssetItem.formatBytes(resultSize)) (\(String(format: "%.1f%%", compressionRatio * 100)))")

        // 如果压缩过度，使用更保守的质量重新压缩
        if compressionRatio < maxCompressionRatio {
            print("⚠️ [MozJPEG] 检测到过度压缩 (压缩率 \(String(format: "%.1f%%", compressionRatio * 100)))，使用保守参数重试")

            // 删除过度压缩的结果
            try? FileManager.default.removeItem(at: outputURL)

            // 使用更保守的质量重新压缩 (提高质量)
            let conservativeQuality = min(95, quality + 15)  // 提高质量，最多95
            let conservativeSize = try await compressWithQuality(
                inputURL: inputURL,
                outputURL: outputURL,
                quality: conservativeQuality,
                originalSize: originalSize
            )

            let newRatio = Double(conservativeSize) / Double(originalSize)

            // 如果仍然过度压缩（比如低于10%），使用极高质量
            if newRatio < 0.1 {
                print("🚨 [MozJPEG] 极端过度压缩检测 (压缩率 \(String(format: "%.1f%%", newRatio * 100)))，使用最大质量保护")

                // 删除结果，使用最大质量参数
                try? FileManager.default.removeItem(at: outputURL)

                let maxQuality = 100  // 最高质量
                let maxQualitySize = try await compressWithQuality(
                    inputURL: inputURL,
                    outputURL: outputURL,
                    quality: maxQuality,
                    originalSize: originalSize
                )

                let finalRatio = Double(maxQualitySize) / Double(originalSize)
                print("🛡️ [MozJPEG] 最大质量保护结果: \(AssetItem.formatBytes(maxQualitySize)) (\(String(format: "%.1f%%", finalRatio * 100)))")

                return maxQualitySize
            }

            print("✅ [MozJPEG] 保守压缩结果: \(AssetItem.formatBytes(conservativeSize)) (\(String(format: "%.1f%%", newRatio * 100)))")

            return conservativeSize
        }

        return resultSize
    }

    /// 使用指定质量压缩
    private func compressWithQuality(
        inputURL: URL,
        outputURL: URL,
        quality: Int,
        originalSize: Int64
    ) async throws -> Int64 {
        // 查找 cjpeg (MozJPEG) 可执行文件
        let cjpegPath = try findCJPEGExecutable()

        // 构建命令参数
        var arguments = [
            "-quality", String(quality),
            "-optimize",
            "-outfile", outputURL.path
        ]

        if progressive {
            arguments.insert("-progressive", at: 0)
        }

        // 添加输入文件
        arguments.append(inputURL.path)

        print("🔧 [MozJPEG] 执行命令: \(arguments.joined(separator: " "))")

        // 执行压缩
        let (output, error, exitCode) = try await executeProcess(
            executablePath: cjpegPath,
            arguments: arguments
        )

        // 检查执行结果
        guard exitCode == 0 else {
            throw CompressionError.compressionFailed(
                "mozjpeg 失败: \(error.isEmpty ? output : error)"
            )
        }

        // 验证输出文件是否存在
        guard FileManager.default.fileExists(atPath: outputURL.path) else {
            throw CompressionError.invalidOutput
        }

        // 获取压缩后文件大小
        let attributes = try FileManager.default.attributesOfItem(atPath: outputURL.path)
        guard let fileSize = attributes[.size] as? Int64 else {
            throw CompressionError.invalidOutput
        }

        // 如果压缩后反而更大，使用原文件
        if fileSize > originalSize {
            print("ℹ️ [MozJPEG] 压缩后文件更大，使用原始文件")
            try FileManager.default.removeItem(at: outputURL)
            try FileManager.default.copyItem(at: inputURL, to: outputURL)
            return originalSize
        }

        return fileSize
    }
    
    // MARK: - 私有方法
    
    /// 查找 cjpeg 可执行文件
    private func findCJPEGExecutable() throws -> String {
        print("🔍 [MozJPEG] 开始查找 cjpeg 可执行文件...")
        
        // 1. 尝试从应用程序 Bundle Resources/Tools 中获取
        print("🔍 [MozJPEG] 检查 Bundle Resources/Tools...")
        if let resourcePath = Bundle.main.resourcePath {
            let toolPath = (resourcePath as NSString).appendingPathComponent("Tools/cjpeg")
            print("🔎 [MozJPEG] 检查: \(toolPath)")
            if FileManager.default.fileExists(atPath: toolPath) {
                let readable = FileManager.default.isReadableFile(atPath: toolPath)
                let executable = FileManager.default.isExecutableFile(atPath: toolPath)
                print("   存在性: ✅, 可读: \(readable ? "✅" : "❌"), 可执行: \(executable ? "✅" : "❌")")
                if readable && executable {
                    print("✅ [MozJPEG] 在 Bundle/Resources/Tools 中找到: \(toolPath)")
                    return toolPath
                }
            }
        }
        
        // 2. 尝试从应用程序 Bundle 根目录获取
        print("🔍 [MozJPEG] 检查 Bundle 根目录...")
        if let bundlePath = Bundle.main.path(forResource: "cjpeg", ofType: nil) {
            print("✅ [MozJPEG] 在 Bundle 中找到: \(bundlePath)")
            return bundlePath
        }
        print("❌ [MozJPEG] Bundle 中未找到")
        
        // 3. 尝试从系统路径获取
        print("🔍 [MozJPEG] 检查系统路径...")
        let systemPaths = [
            "/usr/local/bin/cjpeg",
            "/opt/homebrew/bin/cjpeg",
            "/usr/bin/cjpeg",
            "/opt/mozjpeg/bin/cjpeg"
        ]
        
        for path in systemPaths {
            print("🔎 [MozJPEG] 检查: \(path)")
            let exists = FileManager.default.fileExists(atPath: path)
            print("   存在性: \(exists ? "✅ 存在" : "❌ 不存在")")
            
            if exists {
                // 检查权限
                let readable = FileManager.default.isReadableFile(atPath: path)
                let executable = FileManager.default.isExecutableFile(atPath: path)
                print("   可读: \(readable ? "✅" : "❌"), 可执行: \(executable ? "✅" : "❌")")
                
                if readable && executable {
                    print("✅ [MozJPEG] 找到可用的 cjpeg: \(path)")
                    return path
                } else {
                    print("⚠️ [MozJPEG] 文件存在但权限不足")
                }
            }
        }
        
        // 4. 尝试使用 which 命令查找
        print("🔍 [MozJPEG] 尝试使用 which 命令...")
        if let whichPath = try? executeWhich("cjpeg") {
            print("✅ [MozJPEG] which 找到: \(whichPath)")
            return whichPath
        }
        print("❌ [MozJPEG] which 命令也未找到")
        
        print("❌ [MozJPEG] 所有查找方式都失败")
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
        print("🚀 [MozJPEG] 准备执行外部进程")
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
                
                print("✅ [MozJPEG] 进程结束")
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
                print("✅ [MozJPEG] Process 启动成功，PID: \(process.processIdentifier)")
            } catch {
                print("❌ [MozJPEG] Process 启动失败")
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

