//
//  ClipboardMonitor.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import Foundation
import AppKit

class ClipboardMonitor {
  private var timer: Timer?
  private var lastChangeCount: Int = NSPasteboard.general.changeCount
  var onNewItem: ((NSPasteboardItem) -> Void)?
  
  func start() {
    timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true, block: { [weak self] _ in
      self?.checkPasteBoard()
    })
    
    if let timer = timer {
      RunLoop.main.add(timer, forMode: .common)
    }
    
  }
  
  func stop() {
    timer?.invalidate()
    timer = nil
  }
  
  private func checkPasteBoard() {
    let pasteboard = NSPasteboard.general
    if pasteboard.changeCount != lastChangeCount {
      lastChangeCount = pasteboard.changeCount
      if let item = pasteboard.propertyList(forType: .string) as? NSPasteboardItem {
        onNewItem?(item)
      }
    }
  }
  
  // 更新 changeCount，用于标记程序主动复制的内容，避免被监控再次记录
  func updateChangeCount() {
    lastChangeCount = NSPasteboard.general.changeCount
  }
  
}
