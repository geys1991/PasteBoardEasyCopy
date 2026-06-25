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
  private let store = ClipboardStore()

  @Published var items: [ClipboardItem] = []

  init() {
    changeCount = pasteboard.changeCount
    items = store.loadAll()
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
      let appInfo = AppIconHelper.getCurrentAppInfo()

      if let imageData = pasteboard.data(forType: .png) ?? pasteboard.data(forType: .tiff) {
          let item = ClipboardItem(
              content: .image(imageData),
              timestamp: Date(),
              appName: appInfo.name,
              appBundleIdentifier: appInfo.bundleId
          )
          insertNewItem(item)
      } else if let str = pasteboard.string(forType: .string) {
          let item = ClipboardItem(
              content: .text(str),
              timestamp: Date(),
              appName: appInfo.name,
              appBundleIdentifier: appInfo.bundleId
          )
          insertNewItem(item)
      }
  }

  func insertNewItem(_ item: ClipboardItem) {
      guard items.first?.content != item.content else { return }
      items.insert(item, at: 0)
      store.insert(item)
  }

  func moveItem(id: UUID, toTab tabId: String) {
      guard let index = items.firstIndex(where: { $0.id == id }) else { return }
      items[index].tabId = tabId
      store.update(items[index])
  }

  func setNote(id: UUID, note: String?) {
      guard let index = items.firstIndex(where: { $0.id == id }) else { return }
      items[index].note = note
      store.update(items[index])
  }

  func removeItem(at index: Int) {
      guard index < items.count else { return }
      let item = items[index]
      items.remove(at: index)
      store.delete(id: item.id)
  }

  func clearAll() {
      items.removeAll()
      store.clearAll()
  }

  func updateChangeCount() {
      changeCount = pasteboard.changeCount
  }

}
