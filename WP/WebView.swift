//
//  WebView.swift
//  WP
//
//  功能：WebKit 视图的 SwiftUI 封装器，用于显示 HTML 内容
//  依赖：WebKit, SwiftUI
//  输入：URLRequest 或本地 HTML 文件路径
//  输出：WebKit 渲染的 Web 内容
//  实现：使用 UIViewRepresentable 协议将 WKWebView 包装为 SwiftUI 组件
//

import SwiftUI
import WebKit

struct WebView: UIViewRepresentable {
    let request: URLRequest?
    let htmlPath: String?
    let webView: WKWebView
    
    init(request: URLRequest? = nil, htmlPath: String? = nil, configuration: WKWebViewConfiguration? = nil) {
        self.request = request
        self.htmlPath = htmlPath
        self.webView = WKWebView(frame: .zero, configuration: configuration ?? WKWebViewConfiguration())
    }
    
    func makeUIView(context: Context) -> WKWebView {
        // 设置代理
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        
        // 加载内容
        if let request = request {
            webView.load(request)
        } else if let path = htmlPath {
            loadLocalHTMLFile(atPath: path)
        }
        
        return webView
    }
    
    func updateUIView(_ uiView: WKWebView, context: Context) {
        // 更新逻辑已在 makeUIView 中处理
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    func loadLocalHTMLFile(atPath path: String) {
        let fileURL = URL(fileURLWithPath: path)
        do {
            let htmlString = try String(contentsOf: fileURL, encoding: .utf8)
            let baseURL = fileURL.deletingLastPathComponent()
            webView.loadHTMLString(htmlString, baseURL: baseURL)
        } catch {
            print("Error loading HTML file: \(error.localizedDescription)")
        }
    }
    
    class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: WebView
        
        init(_ parent: WebView) {
            self.parent = parent
        }
    }
}