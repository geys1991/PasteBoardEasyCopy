//
//  ClipboardManager.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import Foundation
import AppKit

class ClipboardManager: ObservableObject {
  
  private let pasteboard = NSPasteboard.general
  private var changeCount: Int
  
  var onNewCopy: ((String) -> Void)?
  
  @Published var items: [String] = []  
  
  init() {
    changeCount = pasteboard.changeCount
    startPolling()
  }
  
  private func startPolling() {
    Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in
      if self.pasteboard.changeCount != self.changeCount {
        self.changeCount = self.pasteboard.changeCount
        self.handlePasteboardChange()
      }
    }
  }
  
  private func handlePasteboardChange() {
      if let str = pasteboard.string(forType: .string) {
          onNewCopy?(str)
      }
  }
  

  func insertNewItem(_ text: String) {
      if items.first != text {              // 去重
          items.insert(text, at: 0)
      }
  }
  
  // 更新 changeCount，用于标记程序主动复制的内容，避免被监控再次记录
  func updateChangeCount() {
      changeCount = pasteboard.changeCount
  }
  
}
