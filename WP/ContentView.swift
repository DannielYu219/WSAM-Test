// 文件名: ContentView.swift
// 功能: 应用的主界面，展示导入的Web应用列表，提供导入、运行和删除功能
// 依赖: SwiftUI, UIKit
// 输入: 用户交互（导入、运行、删除操作）
// 输出: Web应用列表展示、文件导入界面、应用运行
// 实现方式: 使用SwiftUI构建UI，通过环境对象访问WebAppManager，使用FileImporter处理文件导入

import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var webAppManager = WebAppManager.shared
    @State private var isFileImporterPresented = false
    @State private var showAlert = false
    @State private var alertMessage = ""
    @State private var isFullScreenViewPresented = false
    @State private var appToRun: WebAppInfo?
    
    var body: some View {
        NavigationView {
            VStack {
                // 导入按钮
                Button(action: {
                    isFileImporterPresented = true
                }) {
                    Label("导入HTML文件", systemImage: "doc.badge.plus")
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }
                .padding()
                
                // 已导入应用列表
                List(webAppManager.importedApps) { app in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(app.name)
                                .font(.headline)
                            Text(app.formattedDate)
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                        
                        Spacer()
                        
                        // 文件状态指示器
                        if !app.fileExists {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                                .help("文件不存在")
                        }
                        
                        Button(action: {
                            runWebApp(app)
                        }) {
                            Label("运行", systemImage: "play.circle")
                                .foregroundColor(.green)
                        }
                        .disabled(!app.fileExists)
                        
                        Button(action: {
                            deleteWebApp(app)
                        }) {
                            Label("删除", systemImage: "trash")
                                .foregroundColor(.red)
                        }
                    }
                }
                .navigationTitle("Web应用管理")
                .refreshable {
                    // 刷新列表，清理不存在的文件
                    webAppManager.loadApps()
                }
            }
        }
        .fileImporter(
            isPresented: $isFileImporterPresented,
            allowedContentTypes: [.html, .htm, .xhtml],
            allowsMultipleSelection: false
        ) { result in
            handleFileImport(result)
        }
        .sheet(isPresented: $isFullScreenViewPresented) {
            if let app = appToRun {
                FullScreenWebView(appInfo: app, onDismiss: {
                    isFullScreenViewPresented = false
                    appToRun = nil
                })
            }
        }
        .alert(isPresented: $showAlert) {
            Alert(title: Text("提示"), message: Text(alertMessage), dismissButton: .default(Text("确定")))
        }
    }
    
    // 处理文件导入
    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let fileURL = urls.first else { return }
            
            // 导入应用
            if webAppManager.importWebApp(from: fileURL) {
                showAlert(message: "文件导入成功")
            } else {
                showAlert(message: "请选择有效的HTML文件")
            }
        case .failure(let error):
            showAlert(message: "导入失败: \(error.localizedDescription)")
        }
    }
    
    // 运行Web应用
    private func runWebApp(_ app: WebAppInfo) {
        // 检查文件是否存在
        if app.fileExists {
            // 设置当前运行的应用
            webAppManager.currentApp = app
            appToRun = app
            isFullScreenViewPresented = true
        } else {
            showAlert(message: "无法打开应用，文件可能已损坏或被删除")
            // 从列表中移除不存在的文件
            deleteWebApp(app)
        }
    }
    
    // 删除Web应用
    private func deleteWebApp(_ app: WebAppInfo) {
        do {
            // 删除文件
            if FileManager.default.fileExists(atPath: app.filePath) {
                try FileManager.default.removeItem(atPath: app.filePath)
            }
            // 从列表中移除
            webAppManager.importedApps.removeAll { $0.id == app.id }
            webAppManager.saveApps()
        } catch {
            showAlert(message: "删除失败: \(error.localizedDescription)")
        }
    }
    
    // 显示提示信息
    private func showAlert(message: String) {
        alertMessage = message
        showAlert = true
    }
}

#Preview {
    ContentView()
}
