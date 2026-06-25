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

  @Published var items: [ClipboardItem] = []

  init() {
    changeCount = pasteboard.changeCount
    startPolling()
  }

  private func startPolling() {
    Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in
      guard let self = self else { return }
      if self.pasteboard.changeCount != self.changeCount {
        self.changeCount = self.pasteboard.changeCount
        self.handlePasteboardChange()
      }
    }
  }

  private func handlePasteboardChange() {
      if let str = pasteboard.string(forType: .string) {
          let appInfo = AppIconHelper.getCurrentAppInfo()
          let item = ClipboardItem(
              text: str,
              timestamp: Date(),
              appName: appInfo.name,
              appBundleIdentifier: appInfo.bundleId
          )
          insertNewItem(item)
      }
  }

  func insertNewItem(_ item: ClipboardItem) {
      if items.first?.text != item.text {
          items.insert(item, at: 0)
      }
  }

  func moveItem(id: UUID, toTab tabId: String) {
      guard let index = items.firstIndex(where: { $0.id == id }) else { return }
      items[index].tabId = tabId
  }

  func removeItem(at index: Int) {
      guard index < items.count else { return }
      items.remove(at: index)
  }

  func clearAll() {
      items.removeAll()
  }

  func updateChangeCount() {
      changeCount = pasteboard.changeCount
  }

}
