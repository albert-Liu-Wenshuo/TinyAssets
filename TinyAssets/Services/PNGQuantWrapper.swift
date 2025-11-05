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
    
    // MARK: - 初始化
    
    init(qualityRange: String = "65-85", skipIfLarger: Bool = true) {
        self.qualityRange = qualityRange
        self.skipIfLarger = skipIfLarger
    }
    
    // MARK: - 公开方法
    
    /// 压缩 PNG 文件
    /// - Parameters:
    ///   - inputURL: 输入文件 URL
    ///   - outputURL: 输出文件 URL
    /// - Returns: 压缩后的文件大小
    func compress(input inputURL: URL, output outputURL: URL) async throws -> Int64 {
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
        
        // 执行压缩
        let (output, error, exitCode) = try await executeProcess(
            executablePath: pngquantPath,
            arguments: arguments
        )
        
        // 检查执行结果
        guard exitCode == 0 || exitCode == 99 else {
            // exitCode 99 表示输出文件更大，这种情况下保留原文件
            throw CompressionError.compressionFailed(
                "pngquant 失败: \(error.isEmpty ? output : error)"
            )
        }
        
        // 如果 exitCode == 99，表示压缩后更大，返回原始大小
        if exitCode == 99 {
            // 复制原文件到输出位置
            try FileManager.default.copyItem(at: inputURL, to: outputURL)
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
        // 1. 尝试从应用程序 Bundle 中获取
        if let bundlePath = Bundle.main.path(forResource: "pngquant", ofType: nil) {
            return bundlePath
        }
        
        // 2. 尝试从系统路径获取
        let systemPaths = [
            "/usr/local/bin/pngquant",
            "/opt/homebrew/bin/pngquant",
            "/usr/bin/pngquant"
        ]
        
        for path in systemPaths {
            if FileManager.default.fileExists(atPath: path) {
                return path
            }
        }
        
        // 3. 尝试使用 which 命令查找
        if let whichPath = try? executeWhich("pngquant") {
            return whichPath
        }
        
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
                
                continuation.resume(returning: (output, error, process.terminationStatus))
            }
            
            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}

