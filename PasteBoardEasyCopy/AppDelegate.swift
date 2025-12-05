//
//  AppDelegate.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import Cocoa
import HotKey

@main
class AppDelegate: NSObject, NSApplicationDelegate {
  
  var statusItem: NSStatusItem!
  
  let clipboardManager = ClipboardManager()
  var viewModel: ClipboardViewModel!
  var panelController: FloatingPanelController!
  var clipboardMonitor: ClipboardMonitor!
  
  func applicationDidFinishLaunching(_ aNotification: Notification) {
    
    NSApp.setActivationPolicy(.accessory)
    setupMenuBarIcon()



    clipboardManager.onNewCopy = { [weak self] text in
      DispatchQueue.main.async {
        self?.viewModel.items.insert(text, at: 0)
      }
      
    }
    
    // 初始化 ViewModel
    viewModel = ClipboardViewModel(manager: clipboardManager)
    
    // 初始化 ClipboardMonitor
    clipboardMonitor = ClipboardMonitor()
    clipboardMonitor.onNewItem = { [weak self] pasteboard in
      if let str = pasteboard.string(forType: .string) {
        self?.clipboardManager.insertNewItem(str)
      }
    }
    clipboardMonitor.start()
    
    // 将 ClipboardMonitor 设置到 ViewModel，用于避免点击复制时被再次记录
    viewModel.setClipboardMonitor(clipboardMonitor)
    
    // 初始化 PanelController
    panelController = FloatingPanelController(viewModel: viewModel)
    
    // 设置全局快捷键
    HotkeyManager.shared.onTogglePanel = { [weak self] in
      self?.panelController.toggle()
    }
    HotkeyManager.shared.setupHotkey()
    
    print("App started")
  }
  
  func applicationWillTerminate(_ aNotification: Notification) {}
  
  func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }
  
  func setupMenuBarIcon() {
      statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

      if let button = statusItem.button {
          button.image = NSImage(named: "icon-mac-menu") // 你要准备一个 icon
          button.action = #selector(menuBarButtonClicked)
          button.target = self
      }

      let menu = NSMenu()
      menu.addItem(NSMenuItem(title: "打开剪贴板", action: #selector(togglePanel), keyEquivalent: ""))
      menu.addItem(NSMenuItem.separator())
      menu.addItem(NSMenuItem(title: "退出", action: #selector(quitApp), keyEquivalent: "q"))
      statusItem.menu = menu
  }
  
  @objc func menuBarButtonClicked() {
      panelController.toggle()
  }

  @objc func togglePanel() {
      panelController.toggle()
  }

  @objc func quitApp() {
      NSApp.terminate(nil)
  }
}

extension  AppDelegate {
  
}
