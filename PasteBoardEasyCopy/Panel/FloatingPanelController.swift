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
let sidebarWidth: CGFloat = 224       // 侧边栏宽度
let headerHeight: CGFloat = 72        // 标题栏高度
let contentHeight: CGFloat = 248      // 内容区域高度
let footerHeight: CGFloat = 40        // 底部栏高度
let panelHeight: CGFloat = headerHeight + contentHeight + footerHeight  // 总高度 360
let panelCornerRadius: CGFloat = 20

/// 窗口内容的根视图：子视图按连续圆角裁切，阴影跟着圆角走，避免直角窗口边缘露出来。
final class SmoothPanelRootView: NSView {
    private let hostedContent: NSView

    init(content: NSView) {
        hostedContent = content
        super.init(frame: content.bounds)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.masksToBounds = false

        hostedContent.wantsLayer = true
        hostedContent.layer?.backgroundColor = NSColor.clear.cgColor
        hostedContent.layer?.cornerRadius = panelCornerRadius
        hostedContent.layer?.cornerCurve = .continuous
        hostedContent.layer?.masksToBounds = true
        hostedContent.autoresizingMask = [.width, .height]
        addSubview(hostedContent)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        hostedContent.frame = bounds
        guard let layer else { return }
        layer.shadowPath = CGPath(
            roundedRect: bounds,
            cornerWidth: panelCornerRadius,
            cornerHeight: panelCornerRadius,
            transform: nil
        )
        layer.shadowColor = NSColor.black.withAlphaComponent(0.28).cgColor
        layer.shadowOpacity = 1
        layer.shadowRadius = 22
        layer.shadowOffset = CGSize(width: 0, height: -8)
        window?.invalidateShadow()
    }
}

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
    panel.hasShadow = false
    panel.backgroundColor = .clear
    panel.isOpaque = false

    super.init(window: panel)

    viewModel.onItemCopied = { [weak self] in
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
        self?.hide()
      }
    }
    viewModel.onRequestClose = { [weak self] in
      self?.hide()
    }

    let hosting = NSHostingView(rootView: FloatingClipboardPanel(viewModel: viewModel))
    panel.contentView = SmoothPanelRootView(content: hosting)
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
