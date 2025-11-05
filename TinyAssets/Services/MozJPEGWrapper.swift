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
    
    // MARK: - 初始化
    
    init(quality: Int = 80, progressive: Bool = true) {
        self.quality = quality
        self.progressive = progressive
    }
    
    // MARK: - 公开方法
    
    /// 压缩 JPEG 文件
    /// - Parameters:
    ///   - inputURL: 输入文件 URL
    ///   - outputURL: 输出文件 URL
    /// - Returns: 压缩后的文件大小
    func compress(input inputURL: URL, output outputURL: URL) async throws -> Int64 {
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
        let originalAttributes = try FileManager.default.attributesOfItem(atPath: inputURL.path)
        if let originalSize = originalAttributes[.size] as? Int64, fileSize > originalSize {
            try FileManager.default.removeItem(at: outputURL)
            try FileManager.default.copyItem(at: inputURL, to: outputURL)
            return originalSize
        }
        
        return fileSize
    }
    
    // MARK: - 私有方法
    
    /// 查找 cjpeg 可执行文件
    private func findCJPEGExecutable() throws -> String {
        // 1. 尝试从应用程序 Bundle 中获取
        if let bundlePath = Bundle.main.path(forResource: "cjpeg", ofType: nil) {
            return bundlePath
        }
        
        // 2. 尝试从系统路径获取
        let systemPaths = [
            "/usr/local/bin/cjpeg",
            "/opt/homebrew/bin/cjpeg",
            "/usr/bin/cjpeg",
            "/opt/mozjpeg/bin/cjpeg"
        ]
        
        for path in systemPaths {
            if FileManager.default.fileExists(atPath: path) {
                return path
            }
        }
        
        // 3. 尝试使用 which 命令查找
        if let whichPath = try? executeWhich("cjpeg") {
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

