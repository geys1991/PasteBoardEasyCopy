//
//  FloatingPanelController.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import Foundation
import SwiftUI
import QuartzCore

// 面板尺寸配置
let sidebarWidth: CGFloat = 200       // 侧边栏宽度
let headerHeight: CGFloat = 48        // 标题栏高度
let contentHeight: CGFloat = 280      // 内容区域高度
let footerHeight: CGFloat = 32        // 底部栏高度
let panelHeight: CGFloat = headerHeight + contentHeight + footerHeight  // 总高度 360

// NSPanel 子类：允许成为 key window，支持文本输入
class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

class FloatingPanelController: NSWindowController {

  private var viewModel: ClipboardViewModel
  private var globalEventMonitor: Any?

  init(viewModel: ClipboardViewModel) {
    self.viewModel = viewModel

    let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
    let panelWidth = screenFrame.width * 0.8

    let panel = FloatingPanel(
      contentRect: NSRect(x: screenFrame.minX, y: screenFrame.minY, width: panelWidth, height: panelHeight),
      styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless],
      backing: .buffered,
      defer: false
    )

    panel.isFloatingPanel = true
    panel.level = .floating
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    panel.isMovable = false
    panel.hasShadow = true
    panel.backgroundColor = .clear
    panel.isOpaque = false

    super.init(window: panel)

    viewModel.onItemCopied = { [weak self] in
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
        self?.hide()
      }
    }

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
    guard let screen = NSScreen.main else { return }
    let visibleFrame = screen.visibleFrame

    let tempContentRect = NSRect(x: 0, y: 0, width: 100, height: 100)
    let tempWindow = NSWindow(
      contentRect: tempContentRect,
      styleMask: [.titled, .fullSizeContentView],
      backing: .buffered,
      defer: true
    )
    let tempFrameRect = tempWindow.frameRect(forContentRect: tempContentRect)
    let titlebarHeight = tempFrameRect.height - tempContentRect.height

    let targetY = visibleFrame.minY - titlebarHeight
    let width = visibleFrame.width * 0.8
    let x = (visibleFrame.width - width) / 2 + visibleFrame.minX

    var frame = window.frame
    frame.size.width = width
    frame.size.height = panelHeight
    frame.origin.x = x
    frame.origin.y = visibleFrame.minY - panelHeight - titlebarHeight

    window.setFrame(frame, display: false)
    window.makeKeyAndOrderFront(nil)

    NSAnimationContext.runAnimationGroup { ctx in
      ctx.duration = 0.125
      ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
      frame.origin.y = targetY
      window.animator().setFrame(frame, display: true)
    }

    setupGlobalEventMonitor()
  }

  func hide() {
    guard let window = window else { return }
    removeGlobalEventMonitor()
    guard let screen = NSScreen.main else { return }
    let visibleFrame = screen.visibleFrame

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
      ctx.duration = 0.15
      ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
      var frame = window.frame
      frame.origin.y = visibleFrame.minY - panelHeight - titlebarHeight
      window.animator().setFrame(frame, display: true)
    }, completionHandler: {
      window.orderOut(nil)
    })
  }

  private func setupGlobalEventMonitor() {
    removeGlobalEventMonitor()
    globalEventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
      guard let self = self, let window = self.window, window.isVisible else { return }
      let mouseLocation = NSEvent.mouseLocation
      let windowFrame = window.frame
      if !windowFrame.contains(mouseLocation) {
        self.hide()
      }
    }
  }

  private func removeGlobalEventMonitor() {
    if let monitor = globalEventMonitor {
      NSEvent.removeMonitor(monitor)
      globalEventMonitor = nil
    }
  }
}
