//
//  FloatingPanelController.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import Foundation
import SwiftUI
import QuartzCore

// 面板高度配置（与 FloatingClipboardPanel 保持一致）
let toolBarHeight: CGFloat = 40        // 工具栏高度
let contentViewHeight: CGFloat = 200   // 内容区域（横向滚动列表）高度
let panelHeight: CGFloat = toolBarHeight + contentViewHeight  // 总高度


class FloatingPanelController: NSWindowController {
  
  private var viewModel: ClipboardViewModel   // 保存引用
  private var globalEventMonitor: Any?       // 全局事件监听器
  
  init(viewModel: ClipboardViewModel) {
    self.viewModel = viewModel
    
    // 使用当前主屏幕宽度，让面板宽度占满整个屏幕
    let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 420, height: 200)
    let panelWidth = screenFrame.width
    
    let panel = NSPanel(
      contentRect: NSRect(x: screenFrame.minX, y: screenFrame.minY, width: panelWidth, height: panelHeight),
      styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless],
      backing: .buffered,
      defer: false
    )
    
    panel.isFloatingPanel = true
    panel.level = .floating
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    panel.isMovable = false
    panel.hasShadow = true  // 保持阴影效果
    panel.backgroundColor = .clear  // 设置背景为透明，让 SwiftUI 的 BlurView 控制背景
    panel.isOpaque = false  // 允许透明
    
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
    
    // 紧贴 Dock，无间距
    let bottomMargin: CGFloat = 0 // 距离 Dock 上方的间距（0 表示紧贴）
    
    // 动态计算 titlebar 高度（用于补偿移除 titlebar 后的位置偏移）
    // 创建一个临时的有 titlebar 的窗口来测量实际高度
    let tempContentRect = NSRect(x: 0, y: 0, width: 100, height: 100)
    let tempWindow = NSWindow(
      contentRect: tempContentRect,
      styleMask: [.titled, .fullSizeContentView],
      backing: .buffered,
      defer: true
    )
    let tempFrameRect = tempWindow.frameRect(forContentRect: tempContentRect)
    let titlebarHeight = tempFrameRect.height - tempContentRect.height
    
    // 计算目标位置：面板底部应该在 Dock 上方 bottomMargin 像素
    // targetY 是面板底部的 Y 坐标，向下偏移 titlebarHeight 来补偿移除 titlebar 后的位置变化
    let targetY = visibleFrame.minY + bottomMargin - titlebarHeight
    
    // 宽度占满整个可见区域
    let x = visibleFrame.minX
    let width = visibleFrame.width
    
    // 设置窗口大小和位置
    var frame = window.frame
    frame.size.width = width
    frame.size.height = panelHeight
    frame.origin.x = x
    frame.origin.y = visibleFrame.minY - panelHeight - titlebarHeight  // 初始位置在可见区域下方（隐藏状态）
    
    window.setFrame(frame, display: false)
    window.makeKeyAndOrderFront(nil)
    
    NSAnimationContext.runAnimationGroup { ctx in
      ctx.duration = 0.125  // 动画时间减半
      ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
      frame.origin.y = targetY
      window.animator().setFrame(frame, display: true)
    }
    
    // 添加全局鼠标点击监听，点击窗口外时自动隐藏
    setupGlobalEventMonitor()
  }
  
  func hide() {
    guard let window = window else { return }
    
    // 移除全局事件监听
    removeGlobalEventMonitor()
    
    // 获取屏幕信息，用于计算隐藏位置
    guard let screen = NSScreen.main else { return }
    let visibleFrame = screen.visibleFrame
    
    // 动态计算 titlebar 高度
    let tempContentRect = NSRect(x: 0, y: 0, width: 100, height: 100)
    let tempWindow = NSWindow(
      contentRect: tempContentRect,
      styleMask: [.titled, .fullSizeContentView],
      backing: .buffered,
      defer: true
    )
    let tempFrameRect = tempWindow.frameRect(forContentRect: tempContentRect)
    let titlebarHeight = tempFrameRect.height - tempContentRect.height
    
    NSAnimationContext.runAnimationGroup({ ctx in
      ctx.duration = 0.15  // 动画时间减半
      ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)  // 使用缓入效果
      
      // 下移消失 - 使用 setFrame 确保动画生效
      var frame = window.frame
      frame.origin.y = visibleFrame.minY - panelHeight - titlebarHeight
      window.animator().setFrame(frame, display: true)
    }, completionHandler: {
      window.orderOut(nil)
    })
  }
  
  // 设置全局事件监听，点击窗口外时隐藏
  private func setupGlobalEventMonitor() {
    // 先移除之前的监听器
    removeGlobalEventMonitor()
    
    globalEventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
      guard let self = self, let window = self.window, window.isVisible else { return }
      
      // 获取鼠标在屏幕上的位置（屏幕坐标，左下角为原点）
      let mouseLocation = NSEvent.mouseLocation
      
      // 获取窗口的屏幕坐标 frame
      let windowFrame = window.frame
      
      // 检查点击是否在窗口外
      // macOS 坐标系统：左下角为原点，所以需要转换
      // windowFrame 已经是屏幕坐标，mouseLocation 也是屏幕坐标
      if !windowFrame.contains(mouseLocation) {
        self.hide()
      }
    }
  }
  
  // 移除全局事件监听
  private func removeGlobalEventMonitor() {
    if let monitor = globalEventMonitor {
      NSEvent.removeMonitor(monitor)
      globalEventMonitor = nil
    }
  }
}
