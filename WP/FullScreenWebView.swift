//
//  FullScreenWebView.swift
//  WP
//
//  功能：全屏显示WebView的视图组件，隐藏所有UI元素，支持手势退出
//  依赖：SwiftUI, WebKit, UIKit
//  输入：HTML文件路径
//  输出：全屏WebView显示，覆盖整个屏幕（包括Safe Area）
//  实现：使用SwiftUI构建全屏视图，配置WebView，添加手势识别器
//

// 文件名: FullScreenWebView.swift
// 功能: 全屏展示Web应用的视图，隐藏所有UI元素，支持WebGPU和高级特性
// 依赖: SwiftUI, WebKit, UIKit
// 输入: WebAppInfo对象、退出回调函数
// 输出: 全屏WebView展示、错误处理、状态保存和恢复
// 实现方式: 使用WKWebView加载HTML内容，通过UIKit API隐藏系统UI，实现双指点击退出功能

import SwiftUI
import WebKit
import UIKit

struct FullScreenWebView: View {
    let appInfo: WebAppInfo
    let onDismiss: () -> Void
    let webViewManager = WebAppManager.shared
    @State private var webView: WKWebView?
    @State private var errorMessage: String?
    @State private var webViewState: WebViewState? // 保存WebView状态
    @Environment(\.scenePhase) private var scenePhase
    
    var body: some View {
        ZStack {
            CustomWebView(htmlPath: appInfo.filePath, webView: $webView)
                .edgesIgnoringSafeArea(.all)
                .background(Color.black)
                .gesture(
                    // 添加双指点击手势用于退出全屏模式
                    TapGesture(count: 2)
                        .onEnded {
                            exitFullScreen()
                        }
                )
            
            // 错误提示
            if let error = errorMessage {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Text(error)
                            .foregroundColor(.white)
                            .padding()
                            .background(Color.red.opacity(0.8))
                            .cornerRadius(8)
                            .padding()
                        Spacer()
                    }
                    Spacer()
                }
            }
        }
        .edgesIgnoringSafeArea(.all)
        .statusBar(hidden: true)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            setupFullScreenMode()
        }
        .onDisappear {
            // 调用dismiss回调
            onDismiss()
        }
        .onChange(of: scenePhase) { phase in
            handleScenePhaseChange(phase)
        }
    }
    
    // 处理场景阶段变化
    private func handleScenePhaseChange(_ phase: ScenePhase) {
        switch phase {
        case .active:
            // 应用回到前台
            print("FullScreenWebView进入前台")
        case .inactive, .background:
            // 应用离开前台，确保保存状态
            print("FullScreenWebView离开前台，保存状态")
        @unknown default:
            break
        }
    }
    
    // WebView状态结构体
    struct WebViewState: Equatable {
        var currentURL: URL?
        var scrollPosition: CGPoint?
        var timestamp: Date = Date()
    }
    
    // 设置全屏模式
    private func setupFullScreenMode() {
        // 隐藏所有系统UI元素
        UIApplication.shared.isStatusBarHidden = true
        
        // 设置状态栏样式为暗色
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            windowScene.statusBarManager?.style = .darkContent
            
            // 配置所有窗口为全屏
            for window in windowScene.windows {
                window.autoresizesSubviews = true
                window.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                window.clipsToBounds = true
            }
        }
    }
    
    // 退出全屏模式
    private func exitFullScreen() {
        // 清除当前应用
        webViewManager.currentApp = nil
        
        // 恢复系统UI
        UIApplication.shared.isStatusBarHidden = false
        
        // 通过重置presentationMode返回上一级界面
        if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            scene.statusBarManager?.style = .default
        }
    }
}

struct CustomWebView: UIViewRepresentable {
    let filePath: URL
    @Binding var errorMessage: String?
    @Binding var state: FullScreenWebView.WebViewState?
    
    func makeUIView(context: Context) -> WKWebView {
        // 使用WebAppManager提供的优化配置
        let configuration = WebAppManager.shared.getOptimizedWebViewConfiguration()
        
        // 创建WebView，确保它覆盖整个屏幕（包括Safe Area）
        let webView = WKWebView(
            frame: .zero,
            configuration: configuration
        )
        
        // 设置代理
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        
        // 配置WebView行为以支持全屏显示
        webView.scrollView.decelerationRate = .normal
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never // 重要：忽略Safe Area
        
        // 优化性能设置
        webView.allowsBackForwardNavigationGestures = false
        webView.scrollView.bounces = false
        
        // 设置WebView背景透明，以便更好地控制
        webView.isOpaque = false
        webView.backgroundColor = .black
        
        // 预加载和预热WebView
        warmupWebView(webView)
        
        // 加载本地HTML文件
        loadHTMLFile(webView)
        
        self.webView = webView
        return webView
    }
    
    func updateUIView(_ uiView: WKWebView, context: Context) {
        // 在更新时确保WebView仍然覆盖整个屏幕
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            if let window = windowScene.windows.first {
                uiView.frame = window.bounds
            }
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    // 更新WebView状态
    func updateUIView(_ uiView: WKWebView, context: Context) {
        // 在更新时确保WebView仍然覆盖整个屏幕
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            if let window = windowScene.windows.first {
                uiView.frame = window.bounds
            }
        }
        
        // 如果有保存的状态，可以在这里恢复
        if let savedState = state {
            print("恢复WebView状态，URL: \(savedState.currentURL?.absoluteString ?? "无")")
            // 恢复URL（如果有）
            if let url = savedState.currentURL {
                uiView.load(URLRequest(url: url))
            }
            // 恢复滚动位置（如果有）
            if let scrollPosition = savedState.scrollPosition {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { // 给页面一点时间加载
                    uiView.evaluateJavaScript("window.scrollTo(\(scrollPosition.x), \(scrollPosition.y));") { _, _ in }
                }
            }
        }
    }
    
    // 预热WebView以提高性能
    func warmupWebView(_ webView: WKWebView) {
        let warmupScript = """
        // 预加载JavaScript引擎
        window.performance.mark('webview_warmup_start');
        
        // 启用硬件加速优化
        document.addEventListener('DOMContentLoaded', function() {
            let style = document.createElement('style');
            style.textContent = '@media screen { * { will-change: transform; } }';
            document.head.appendChild(style);
        });
        
        // 优化渲染性能和内存使用
        if (typeof window.requestIdleCallback === 'function') {
            window.requestIdleCallback(function() {
                // 清理不必要的事件监听器
                window.removeEventListener('load', function() {});
                window.performance.mark('webview_warmup_end');
                window.performance.measure('webview_warmup_time', 'webview_warmup_start', 'webview_warmup_end');
            });
        }
        
        // WebGPU性能优化提示
        if (navigator.gpu) {
            console.log('WebGPU is available, performance optimization enabled');
        }
        """
        
        webView.evaluateJavaScript(warmupScript, completionHandler: nil)
    }
    
    // 加载HTML文件，优化性能
    func loadHTMLFile(_ webView: WKWebView) {
        do {
            // 读取HTML内容
            let htmlContent = try String(contentsOf: filePath, encoding: .utf8)
            
            // 获取文件所在目录作为基础URL，以便加载相对资源
            let baseURL = filePath.deletingLastPathComponent()
            
            // 添加性能优化的JavaScript注入
            let optimizedHTML = addPerformanceOptimizations(to: htmlContent)
            
            // 加载优化后的HTML内容
            webView.loadHTMLString(optimizedHTML, baseURL: baseURL)
        } catch {
            print("Error loading HTML file: \(error.localizedDescription)")
            // 加载失败时显示错误页面
            let errorHTML = """<html>
            <body style="background-color: black; color: white; display: flex; justify-content: center; align-items: center; height: 100vh; margin: 0; font-family: Arial, sans-serif;">
                <div style="text-align: center;">
                    <h1>加载失败</h1>
                    <p>\(error.localizedDescription)</p>
                    <p>请检查文件是否存在且格式正确</p>
                </div>
            </body>
            </html>"""
            webView.loadHTMLString(errorHTML, baseURL: nil)
        }
    }
    
    // 添加性能优化的JavaScript代码到HTML
    private func addPerformanceOptimizations(to html: String) -> String {
        let optimizationScript = """
        <script>
        // 性能优化脚本
        (function() {
            // 启用requestAnimationFrame优化
            if (typeof requestAnimationFrame === 'function') {
                window.optimizedRAF = requestAnimationFrame;
            }
            
            // 内存泄漏防护
            window.addEventListener('unload', function() {
                // 清理DOM引用
                window.document.body = null;
            });
            
            // 优化CSS渲染
            document.addEventListener('DOMContentLoaded', function() {
                // 强制硬件加速
                let style = document.createElement('style');
                style.textContent = '@keyframes hardware-accelerate { 0% { transform: translateZ(0); } 100% { transform: translateZ(0); } }';
                document.head.appendChild(style);
            });
            
            // Safe Area处理（确保内容完全填充屏幕）
            if (typeof window.safeAreaPadding === 'undefined') {
                // 创建安全区域处理函数
                window.safeAreaPadding = {
                    top: 0,
                    bottom: 0,
                    left: 0,
                    right: 0
                };
                
                // 应用安全区域样式
                document.documentElement.style.padding = '0px';
                document.body.style.padding = '0px';
                document.body.style.margin = '0px';
                document.body.style.width = '100%';
                document.body.style.height = '100vh';
                document.body.style.overflow = 'hidden';
            }
        })();
        </script>
        """
        
        // 将优化脚本插入到HTML的<head>标签中
        if let headRange = html.range(of: "<head>") {
            var modifiedHTML = html
            modifiedHTML.insert(contentsOf: optimizationScript, at: headRange.upperBound)
            return modifiedHTML
        } else {
            // 如果没有<head>标签，在<html>后添加
            if let htmlRange = html.range(of: "<html>") {
                var modifiedHTML = html
                modifiedHTML.insert(contentsOf: "<head>" + optimizationScript + "</head>", at: htmlRange.upperBound)
                return modifiedHTML
            }
        }
        
        // 如果都没有找到，直接返回原HTML
        return html
    }
    
    class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: CustomWebView
        
        init(_ parent: CustomWebView) {
            self.parent = parent
        }
        
        // 页面开始加载时
        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            // 可以在这里添加加载指示器
            saveWebViewState(webView)
        }
        
        // WebView完成加载时的处理
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            print("WebView finished loading")
            
            // 保存当前URL状态
            saveWebViewState(webView)
            
            // 优化WebView性能的JavaScript
            let performanceOptimizationJS = """
            // 隐藏滚动条并禁用滚动
            document.body.style.overflow = 'hidden';
            document.body.style.position = 'fixed';
            document.body.style.width = '100%';
            document.body.style.height = '100%';
            document.body.style.margin = '0';
            document.body.style.padding = '0';
            document.body.style.boxSizing = 'border-box';
            
            // 设置viewport以获得最佳显示效果
            if (!document.querySelector('meta[name=viewport]')) {
                const meta = document.createElement('meta');
                meta.name = 'viewport';
                meta.content = 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover';
                document.head.appendChild(meta);
            } else {
                document.querySelector('meta[name=viewport]').content = 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover';
            }
            
            // 完全覆盖屏幕，不留底部Safe Area
            document.documentElement.style.position = 'fixed';
            document.documentElement.style.width = '100%';
            document.documentElement.style.height = '100%';
            document.documentElement.style.margin = '0';
            document.documentElement.style.padding = '0';
            document.documentElement.style.boxSizing = 'border-box';
            document.documentElement.style.overflow = 'hidden';
            
            // 设置CSS变量供页面使用
            document.documentElement.style.setProperty('--app-height', window.innerHeight + 'px');
            document.documentElement.style.setProperty('--app-width', window.innerWidth + 'px');
            
            // 检测并报告WebGPU支持状态
            if ('gpu' in navigator) {
                console.log('WebGPU is supported');
            } else {
                console.log('WebGPU is not supported');
            }
            """
            
            webView.evaluateJavaScript(performanceOptimizationJS) { result, error in
                if let error = error {
                    print("JavaScript evaluation error: \(error.localizedDescription)")
                }
            }
        }
        
        // 保存WebView状态
        private func saveWebViewState(_ webView: WKWebView) {
            // 获取当前URL和滚动位置
            let currentURL = webView.url
            
            // 获取滚动位置（需要通过JavaScript获取）
            webView.evaluateJavaScript("[window.scrollX, window.scrollY];") { result, error in
                if error == nil, let values = result as? [Double] {
                    let scrollPosition = CGPoint(x: values[0], y: values[1])
                    
                    // 更新状态
                    self.parent.state = FullScreenWebView.WebViewState(
                        currentURL: currentURL,
                        scrollPosition: scrollPosition
                    )
                } else {
                    // 如果无法获取滚动位置，至少保存URL
                    self.parent.state = FullScreenWebView.WebViewState(
                        currentURL: currentURL,
                        scrollPosition: nil
                    )
                }
            }
        }
        
        // WebView加载失败时的处理
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            print("Navigation error: \(error.localizedDescription)")
            // 显示错误信息
            let errorHTML = "<html><body style=\"background-color: black; color: white; font-family: -apple-system;\"><div style=\"text-align: center; margin-top: 50px;\"><h1>加载错误</h1><p>\(error.localizedDescription)</p></div></body></html>"
            webView.loadHTMLString(errorHTML, baseURL: nil)
        }
        
        // 处理资源加载错误
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            print("Resource loading error: \(error.localizedDescription)")
        }
        
        // 处理JavaScript弹窗
        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            print("JavaScript alert: \(message)")
            completionHandler()
        }
    }
}