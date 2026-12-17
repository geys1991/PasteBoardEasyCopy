//
//  AppDelegate.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import Cocoa
import HotKey
import ServiceManagement

@main
class AppDelegate: NSObject, NSApplicationDelegate {
  
  var statusItem: NSStatusItem!
  
  let clipboardManager = ClipboardManager()
  var viewModel: ClipboardViewModel!
  var panelController: FloatingPanelController!
  
  func applicationDidFinishLaunching(_ aNotification: Notification) {
    
    NSApp.setActivationPolicy(.accessory)
    setupMenuBarIcon()

    // 初始化 ViewModel
    viewModel = ClipboardViewModel(manager: clipboardManager)
    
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
      button.image = NSImage(named: "icon-mac-menu")
      button.action = #selector(menuBarButtonClicked)
      button.target = self
    }

    let menu = NSMenu()
    menu.delegate = self

    let openItem = NSMenuItem(title: "打开剪贴板", action: #selector(togglePanel), keyEquivalent: "v")
    openItem.keyEquivalentModifierMask = [.command, .option]
    menu.addItem(openItem)

    menu.addItem(NSMenuItem.separator())

    let clearItem = NSMenuItem(title: "清空全部", action: #selector(confirmClearAll), keyEquivalent: "")
    clearItem.target = self
    menu.addItem(clearItem)

    menu.addItem(NSMenuItem.separator())

    let launchItem = NSMenuItem(title: "开机启动", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
    launchItem.target = self
    menu.addItem(launchItem)

    menu.addItem(NSMenuItem.separator())
    menu.addItem(NSMenuItem(title: "退出", action: #selector(quitApp), keyEquivalent: "q"))
    statusItem.menu = menu
  }

  @objc func toggleLaunchAtLogin() {
    do {
      if SMAppService.mainApp.status == .enabled {
        try SMAppService.mainApp.unregister()
      } else {
        try SMAppService.mainApp.register()
      }
    } catch {
      print("Failed to toggle launch at login: \(error)")
    }
  }
  
  @objc func menuBarButtonClicked() {
    panelController.toggle()
  }
  
  @objc func togglePanel() {
    panelController.toggle()
  }

  @objc func confirmClearAll() {
      let alert = NSAlert()
      alert.messageText = "清空全部记录？"
      alert.informativeText = "剪贴板历史会被删除，此操作不能撤销。"
      alert.alertStyle = .warning
      alert.addButton(withTitle: "清空")
      alert.addButton(withTitle: "取消")
      if alert.runModal() == .alertFirstButtonReturn {
          viewModel.clearAll()
      }
  }

  @objc func quitApp() {
      NSApp.terminate(nil)
  }
}

extension AppDelegate: NSMenuDelegate {
  func menuWillOpen(_ menu: NSMenu) {
    if let item = menu.item(withTitle: "开机启动") {
      item.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }
  }
}