//
//  TinyAssetsApp.swift
//  TinyAssets
//
//  Created by Project Hydra
//

import SwiftUI

@main
struct TinyAssetsApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified)
        .commands {
            // 文件菜单
            CommandGroup(after: .newItem) {
                Button("选择目录...") {
                    NotificationCenter.default.post(name: .selectDirectory, object: nil)
                }
                .keyboardShortcut("o", modifiers: [.command])
                
                Divider()
                
                Button("开始扫描") {
                    NotificationCenter.default.post(name: .startScan, object: nil)
                }
                .keyboardShortcut("r", modifiers: [.command])
            }
            
            // 编辑菜单
            CommandGroup(after: .pasteboard) {
                Divider()
                
                Button("全选资产") {
                    NotificationCenter.default.post(name: .selectAll, object: nil)
                }
                .keyboardShortcut("a", modifiers: [.command])
                
                Button("取消全选") {
                    NotificationCenter.default.post(name: .deselectAll, object: nil)
                }
                .keyboardShortcut("a", modifiers: [.command, .shift])
            }
            
            // 操作菜单
            CommandMenu("操作") {
                Button("压缩选中") {
                    NotificationCenter.default.post(name: .compressSelected, object: nil)
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])
                
                Divider()
                
                Button("事务历史") {
                    NotificationCenter.default.post(name: .showTransactionHistory, object: nil)
                }
                .keyboardShortcut("h", modifiers: [.command, .option])
                
                Divider()
                
                Button("清理过期备份") {
                    NotificationCenter.default.post(name: .cleanupBackups, object: nil)
                }
            }
        }
    }
}

// MARK: - AppDelegate

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        print("TinyAssets 应用启动")
        
        // 初始化 TransactionManager（清理过期备份）
        Task {
            do {
                let manager = try await TransactionManager()
                await manager.cleanupOldBackups(olderThanDays: 7)
                print("自动清理完成")
            } catch {
                print("初始化失败: \(error.localizedDescription)")
            }
        }
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        print("TinyAssets 应用关闭")
    }
    
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let selectDirectory = Notification.Name("selectDirectory")
    static let startScan = Notification.Name("startScan")
    static let selectAll = Notification.Name("selectAll")
    static let deselectAll = Notification.Name("deselectAll")
    static let compressSelected = Notification.Name("compressSelected")
    static let showTransactionHistory = Notification.Name("showTransactionHistory")
    static let cleanupBackups = Notification.Name("cleanupBackups")
    static let previewSelectedAssets = Notification.Name("previewSelectedAssets")
}

