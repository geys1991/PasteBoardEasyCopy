//
//  FloatingPanelController.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import Foundation
import SwiftUI

// 面板高度配置（与 FloatingClipboardPanel 保持一致）
let toolBarHeight: CGFloat = 60        // 底部工具栏高度
let contentViewHeight: CGFloat = 140   // 内容区域（横向滚动列表）高度
let panelHeight: CGFloat = toolBarHeight + contentViewHeight  // 总高度


class FloatingPanelController: NSWindowController {

    private var viewModel: ClipboardViewModel   // 保存引用

    init(viewModel: ClipboardViewModel) {
        self.viewModel = viewModel

        // 使用当前主屏幕宽度，让面板宽度占满整个屏幕
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 420, height: 200)
        let panelWidth = screenFrame.width

        let panel = NSPanel(
            contentRect: NSRect(x: screenFrame.minX, y: screenFrame.minY, width: panelWidth, height: panelHeight),
            styleMask: [.titled, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovable = false

        super.init(window: panel)

        // 设置复制完成后的回调，自动隐藏面板
        viewModel.onItemCopied = { [weak self] in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self?.hide()
            }
        }

        // 设置 SwiftUI View
        panel.contentView = NSHostingView(rootView: FloatingClipboardPanel(viewModel: viewModel))
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func toggle() {
        if window?.isVisible == true {
            hide()
        } else {
            show()
        }
    }

    func show() {
        guard let window = window else { return }

        // 获取屏幕信息
        guard let screen = NSScreen.main else { return }
        let visibleFrame = screen.visibleFrame  // 排除 Dock 和菜单栏的可见区域
        
        // 增加间距，确保面板明显高于 Dock
        let bottomMargin: CGFloat = 30 // 距离 Dock 上方的间距
        
        // 计算目标位置：面板底部应该在 Dock 上方 bottomMargin 像素
        // targetY 是面板底部的 Y 坐标
        let targetY = visibleFrame.minY + bottomMargin
        
        // 宽度占满整个可见区域
        let x = visibleFrame.minX
        let width = visibleFrame.width
        
        // 设置窗口大小和位置
        var frame = window.frame
        frame.size.width = width
        frame.size.height = panelHeight
        frame.origin.x = x
        frame.origin.y = visibleFrame.minY - panelHeight  // 初始位置在可见区域下方（隐藏状态）
        
        window.setFrame(frame, display: false)
        window.makeKeyAndOrderFront(nil)

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.25
            frame.origin.y = targetY
            window.animator().setFrame(frame, display: true)
        }
    }

    func hide() {
        guard let window = window else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.2
            window.animator().setFrameOrigin(NSPoint(x: window.frame.origin.x, y: -window.frame.height))
        }, completionHandler: {
            window.orderOut(nil)
        })
    }
}
