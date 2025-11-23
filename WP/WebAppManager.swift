//
//  WebAppManager.swift
//  WP
//
//  功能：管理Web应用的核心逻辑，包括文件导入、记录管理等
//  依赖：Foundation, UIKit
//  输入：文件URL、文件操作指令
//  输出：文件信息、导入状态
//  实现：使用单例模式管理文件记录的存取和应用状态
//

// 文件名: WebAppManager.swift
// 功能: 管理Web应用的导入、存储、加载和生命周期
// 依赖: Foundation, UIKit, WebKit
// 输入: HTML文件导入、应用生命周期事件
// 输出: 管理的Web应用列表、优化的WebView配置
// 实现方式: 单例模式管理全局状态，使用@Published属性通知UI更新，文件系统操作存储应用数据

import Foundation
import UIKit
import WebKit

struct WebAppInfo: Identifiable, Codable {
    let id = UUID()
    let name: String
    let filePath: String
    let importDate: Date
    let version: String = "1.0"
    
    // 计算属性，用于显示在列表中
    var displayName: String {
        name
    }
    
    // 格式化导入日期
    var formattedDate: String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .short
        return dateFormatter.string(from: importDate)
    }
    
    // 检查文件是否仍然存在
    var fileExists: Bool {
        FileManager.default.fileExists(atPath: filePath)
    }
}

class WebAppManager: ObservableObject {
    static let shared = WebAppManager()
    
    @Published var importedApps: [WebAppInfo] = []
    @Published var currentApp: WebAppInfo?
    
    // 性能优化相关属性
    private let fileManager = FileManager.default
    private let documentDirectory: URL
    private let appsPlistURL: URL
    private let backupDirectory: URL
    
    // 缓存WebView配置以提高性能
    private var webViewConfiguration: WKWebViewConfiguration?
    
    private init() {
        // 获取文档目录
        documentDirectory = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        appsPlistURL = documentDirectory.appendingPathComponent("importedApps.plist")
        backupDirectory = documentDirectory.appendingPathComponent("backups", isDirectory: true)
        
        // 确保备份目录存在
        createBackupDirectory()
        
        // 预配置WebView以提高性能
        prepareWebViewConfiguration()
        
        // 加载已保存的应用记录
        loadApps()
    }
    
    // 预配置WebView以提高性能
    private func prepareWebViewConfiguration() {
        let configuration = WKWebViewConfiguration()
        
        // 启用性能优化
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        
        // 启用WebGPU（iOS 16+）
        if #available(iOS 16.0, *) {
            configuration.preferences.setValue(true, forKey: "webGPUEnabled")
        }
        
        // 内存优化
        configuration.websiteDataStore = WKWebsiteDataStore.default()
        
        self.webViewConfiguration = configuration
    }
    
    // 获取优化的WebView配置
    func getOptimizedWebViewConfiguration() -> WKWebViewConfiguration {
        if let config = webViewConfiguration {
            return config
        }
        
        // 如果配置不存在，重新创建
        prepareWebViewConfiguration()
        return webViewConfiguration ?? WKWebViewConfiguration()
    }
    
    // MARK: - 应用生命周期管理方法
    
    // 应用进入前台
    func appDidBecomeActive() {
        // 重新加载应用列表，确保数据最新
        loadApps()
        
        // 清理不存在的文件记录
        cleanupMissingFiles()
        
        print("应用进入前台，已更新应用列表")
    }
    
    // 应用暂时离开前台
    func appWillResignActive() {
        // 可以在这里处理临时状态保存
        print("应用即将进入非活动状态")
    }
    
    // 应用进入后台
    func appDidEnterBackground() {
        // 确保应用数据已保存
        saveApps()
        
        // 释放不必要的资源以节省内存
        webViewConfiguration = nil
        
        print("应用进入后台，已保存数据并释放资源")
    }
    
    // 应用将要退出
    func applicationWillTerminate() {
        // 最后一次保存数据
        saveApps()
        
        // 清理所有资源
        cleanupResources()
        
        print("应用即将退出，已完成最终清理")
    }
    
    // 清理资源
    private func cleanupResources() {
        // 清理WebView配置
        webViewConfiguration = nil
        
        // 清理缓存数据
        if #available(iOS 9.0, *) {
            WKWebsiteDataStore.default().removeData(ofTypes: [
                WKWebsiteDataTypeDiskCache,
                WKWebsiteDataTypeMemoryCache,
                WKWebsiteDataTypeCookies
            ], modifiedSince: Date.distantPast) {}
        }
    }
    
    // 创建备份目录
    private func createBackupDirectory() {
        do {
            if !fileManager.fileExists(atPath: backupDirectory.path) {
                try fileManager.createDirectory(at: backupDirectory, withIntermediateDirectories: true, attributes: nil)
            }
        } catch {
            print("Error creating backup directory: \(error.localizedDescription)")
        }
    }
    
    // 导入新的Web应用文件
    func importWebApp(from fileURL: URL) -> Bool {
        // 检查是否为HTML文件
        guard isHTMLFile(fileURL) else {
            return false
        }
        
        do {
            // 获取文件名（不含扩展名）
            let fileName = fileURL.deletingPathExtension().lastPathComponent
            let fileExtension = fileURL.pathExtension
            
            // 创建目标URL
            let targetURL = documentDirectory.appendingPathComponent("\(fileName).\(fileExtension)")
            
            // 如果文件已存在，添加时间戳避免覆盖
            var finalURL = targetURL
            var counter = 1
            while fileManager.fileExists(atPath: finalURL.path) {
                finalURL = documentDirectory.appendingPathComponent("\(fileName)_(\(counter)).\(fileExtension)")
                counter += 1
            }
            
            // 复制文件到应用的文档目录
            try fileManager.copyItem(at: fileURL, to: finalURL)
            
            // 创建应用信息
            let appInfo = WebAppInfo(name: finalURL.deletingPathExtension().lastPathComponent, filePath: finalURL.path, importDate: Date())
            
            // 添加到列表并保存
            importedApps.insert(appInfo, at: 0) // 最新导入的排在前面
            saveApps()
            
            return true
        } catch {
            print("Error importing web app: \(error.localizedDescription)")
            return false
        }
    }
    
    // 检查文件是否为HTML文件
    private func isHTMLFile(_ fileURL: URL) -> Bool {
        let fileExtension = fileURL.pathExtension.lowercased()
        return fileExtension == "html" || fileExtension == "htm" || fileExtension == "xhtml"
    }
    
    // 加载保存的应用列表
    private func loadApps() {
        guard fileManager.fileExists(atPath: appsPlistURL.path) else {
            return
        }
        
        do {
            let data = try Data(contentsOf: appsPlistURL)
            let decoder = PropertyListDecoder()
            
            // 尝试加载应用数据
            var loadedApps = try decoder.decode([WebAppInfo].self, from: data)
            
            // 清理不存在的文件记录
            loadedApps = loadedApps.filter { appInfo in
                let exists = fileManager.fileExists(atPath: appInfo.filePath)
                if !exists {
                    print("Removing non-existent app: \(appInfo.name)")
                }
                return exists
            }
            
            // 按导入日期排序，最新的在前面
            loadedApps.sort { $0.importDate > $1.importDate }
            
            importedApps = loadedApps
        } catch {
            print("Error loading apps: \(error.localizedDescription)")
            
            // 尝试使用旧版格式加载（兼容处理）
            if let oldApps = try? loadLegacyApps() {
                importedApps = oldApps
                saveApps() // 转换为新版格式
                return
            }
            
            // 如果仍然失败，尝试从备份恢复
            restoreFromBackup()
        }
    }
    
    // 加载旧版格式的应用数据（用于向后兼容）
    private func loadLegacyApps() throws -> [WebAppInfo] {
        let data = try Data(contentsOf: appsPlistURL)
        let decoder = PropertyListDecoder()
        
        // 这里可以根据具体的旧版格式进行调整
        // 暂时使用相同的结构，但添加额外的错误处理
        return try decoder.decode([WebAppInfo].self, from: data)
    }
    
    // 保存应用列表到文件
    private func saveApps() {
        do {
            let encoder = PropertyListEncoder()
            encoder.outputFormat = .binary
            let data = try encoder.encode(importedApps)
            
            // 先创建备份
            createBackup()
            
            // 然后保存到主文件
            try data.write(to: appsPlistURL)
        } catch {
            print("Error saving apps: \(error.localizedDescription)")
            
            // 如果保存失败，尝试从备份恢复
            restoreFromBackup()
        }
    }
    
    // 创建备份
    private func createBackup() {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyyMMdd_HHmmss"
        let timestamp = dateFormatter.string(from: Date())
        let backupURL = backupDirectory.appendingPathComponent("importedApps_backup_\(timestamp).plist")
        
        do {
            // 如果主文件存在，创建备份
            if fileManager.fileExists(atPath: appsPlistURL.path) {
                try fileManager.copyItem(at: appsPlistURL, to: backupURL)
                
                // 清理旧备份，只保留最近5个
                cleanupOldBackups()
            }
        } catch {
            print("Error creating backup: \(error.localizedDescription)")
        }
    }
    
    // 从备份恢复
    private func restoreFromBackup() {
        do {
            let backupFiles = try fileManager.contentsOfDirectory(at: backupDirectory, includingPropertiesForKeys: nil)
                .filter { $0.lastPathComponent.hasPrefix("importedApps_backup_") }
                .sorted(by: { $0.lastPathComponent > $1.lastPathComponent }) // 按时间戳倒序
            
            if let latestBackup = backupFiles.first {
                print("Restoring from backup: \(latestBackup.lastPathComponent)")
                try fileManager.copyItem(at: latestBackup, to: appsPlistURL)
                // 重新加载数据
                loadApps()
            }
        } catch {
            print("Error restoring from backup: \(error.localizedDescription)")
        }
    }
    
    // 清理旧备份
    private func cleanupOldBackups() {
        do {
            let backupFiles = try fileManager.contentsOfDirectory(at: backupDirectory, includingPropertiesForKeys: nil)
                .filter { $0.lastPathComponent.hasPrefix("importedApps_backup_") }
                .sorted(by: { $0.lastPathComponent > $1.lastPathComponent }) // 按时间戳倒序
            
            // 删除超过5个的旧备份
            if backupFiles.count > 5 {
                for oldBackup in backupFiles[5...] {
                    try fileManager.removeItem(at: oldBackup)
                }
            }
        } catch {
            print("Error cleaning up old backups: \(error.localizedDescription)")
        }
    }
    
    // 删除指定ID的应用
    func removeApp(id: UUID) {
        if let index = importedApps.firstIndex(where: { $0.id == id }) {
            let app = importedApps[index]
            
            // 删除文件
            do {
                if fileManager.fileExists(atPath: app.filePath) {
                    try fileManager.removeItem(atPath: app.filePath)
                }
                // 从列表中移除
                importedApps.remove(at: index)
                saveApps()
            } catch {
                print("Error removing app: \(error.localizedDescription)")
            }
            
            // 如果是当前应用，清除当前应用
            if currentApp?.id == id {
                currentApp = nil
            }
        }
    }
    
    // 打开指定ID的应用
    func openApp(id: UUID) -> Bool {
        if let app = importedApps.first(where: { $0.id == id }) {
            // 检查文件是否存在
            if app.fileExists {
                currentApp = app
                return true
            } else {
                // 文件不存在，从列表中移除
                removeApp(id: id)
                return false
            }
        }
        return false
    }
    
    // 清理不存在的文件记录
    func cleanupMissingFiles() {
        let validApps = importedApps.filter { appInfo in
            let exists = appInfo.fileExists
            if !exists {
                print("Cleaning up missing app file: \(appInfo.name)")
            }
            return exists
        }
        
        if validApps.count != importedApps.count {
            importedApps = validApps
            saveApps()
        }
    }
    
    // 获取应用的总数
    var appCount: Int {
        importedApps.count
    }
    
    // 检查是否有应用记录
    var hasApps: Bool {
        !importedApps.isEmpty
    }
}