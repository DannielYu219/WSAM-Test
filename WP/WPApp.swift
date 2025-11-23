//
//  WPApp.swift
//  WP
//
//  功能：应用入口点，配置应用的基本设置
//  依赖：SwiftUI, UIKit
//  输入：无
//  输出：配置完成的应用实例
//  实现：设置为全屏应用，隐藏状态栏，配置UI模式
//

// 文件名: WPApp.swift
// 功能: 应用的主入口，设置根视图和生命周期管理
// 依赖: SwiftUI, UIKit
// 输入: 系统生命周期事件
// 输出: 应用UI展示，生命周期事件传递
// 实现方式: 使用SwiftUI的@main标记，通过环境变量监听场景阶段变化，处理前后台切换

import SwiftUI
import UIKit

@main
struct WPApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var webAppManager = WebAppManager.shared
    
    init() {
        // 配置UI以支持全屏模式
        configureUI()
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .statusBar(hidden: true)
                .persistentSystemOverlays(.hidden)
                .environmentObject(webAppManager)
        }
        .onChange(of: scenePhase) { phase in
            handleScenePhaseChange(phase)
        }
    }
    
    // 配置UI设置
    private func configureUI() {
        // 设置状态栏隐藏
        UIApplication.shared.isStatusBarHidden = true
        
        // 配置窗口以支持全屏显示
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            for window in windowScene.windows {
                window.autoresizesSubviews = true
                window.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            }
        }
    }
    
    // 处理场景阶段变化
    private func handleScenePhaseChange(_ phase: ScenePhase) {
        switch phase {
        case .active:
            // 应用进入前台
            UIApplication.shared.isStatusBarHidden = true
            webAppManager.appDidBecomeActive()
        case .inactive:
            // 应用暂时离开前台
            webAppManager.appWillResignActive()
        case .background:
            // 应用进入后台
            webAppManager.appDidEnterBackground()
        @unknown default:
            break
        }
    }
}
