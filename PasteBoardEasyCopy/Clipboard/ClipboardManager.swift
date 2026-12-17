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
    items = store.loadAll().sorted(by: ClipboardItem.displayOrder)
    items = items.map { promotePlainURL($0) }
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
      guard let content = readPasteboardContent() else { return }
      let appInfo = AppIconHelper.getCurrentAppInfo()
      let item = ClipboardItem(
          content: content,
          timestamp: Date(),
          appName: appInfo.name,
          appBundleIdentifier: appInfo.bundleId
      )
      insertNewItem(item)
  }

  func insertNewItem(_ item: ClipboardItem) {
      if let index = items.firstIndex(where: { $0.content == item.content }) {
          items[index].timestamp = item.timestamp
          store.update(items[index])
          items.sort(by: ClipboardItem.displayOrder)
          return
      }
      items.append(item)
      store.insert(item)
      items.sort(by: ClipboardItem.displayOrder)
  }

  func moveItems(fromTab source: String, toTab destination: String) {
      for index in items.indices where items[index].tabId == source {
          items[index].tabId = destination
          store.update(items[index])
      }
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

  func setFavorite(id: UUID, isFavorite: Bool) {
      guard let index = items.firstIndex(where: { $0.id == id }) else { return }
      items[index].isFavorite = isFavorite
      store.update(items[index])
  }

  func setPinned(id: UUID, isPinned: Bool) {
      guard let index = items.firstIndex(where: { $0.id == id }) else { return }
      items[index].isPinned = isPinned
      items[index].pinnedAt = isPinned ? Date() : nil
      store.update(items[index])
      items.sort(by: ClipboardItem.displayOrder)
  }

  func removeItem(id: UUID) {
      guard let index = items.firstIndex(where: { $0.id == id }) else { return }
      items.remove(at: index)
      store.delete(id: id)
  }

  func clearAll() {
      items.removeAll()
      store.clearAll()
  }

  func updateChangeCount() {
      changeCount = pasteboard.changeCount
  }

  private func readPasteboardContent() -> ClipboardContent? {
      if let files = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
         !files.isEmpty {
          return .file(files.map(\.path))
      }

      if pasteboard.types?.contains(.color) == true, let color = NSColor(from: pasteboard) {
          return .color(color.clipboardHex)
      }

      let html = pasteboard.string(forType: .html)
      let rtf = pasteboard.data(forType: .rtf)
      let imageData = pasteboard.data(forType: .png) ?? pasteboard.data(forType: .tiff)

      if let imageData, html == nil, rtf == nil {
          return .image(imageData)
      }

      if html == nil, let url = webURL(on: pasteboard) {
          return .link(url)
      }

      if let html {
          return .html(html: html, plain: ClipboardMarkup.plainText(fromHTML: html))
      }

      if let rtf {
          let plain = NSAttributedString(rtf: rtf, documentAttributes: nil)?.string
              ?? pasteboard.string(forType: .string)
              ?? ""
          return .richText(rtf: rtf, plain: plain)
      }

      if let text = pasteboard.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines),
         !text.isEmpty {
          if let url = ClipboardMarkup.standaloneURL(in: text) {
              return .link(url)
          }
          return .text(text)
      }

      if let imageData {
          return .image(imageData)
      }

      return nil
  }

  private func webURL(on pasteboard: NSPasteboard) -> URL? {
      if let raw = pasteboard.string(forType: .URL),
         let url = ClipboardMarkup.standaloneURL(in: raw) {
          return url
      }
      let urls = pasteboard.readObjects(
          forClasses: [NSURL.self],
          options: [.urlReadingFileURLsOnly: false]
      ) as? [URL]
      return urls?.first { !$0.isFileURL }
  }

  private func promotePlainURL(_ item: ClipboardItem) -> ClipboardItem {
      guard case .text(let value) = item.content,
            let url = ClipboardMarkup.standaloneURL(in: value) else {
          return item
      }
      let promoted = ClipboardItem(
          id: item.id,
          content: .link(url),
          timestamp: item.timestamp,
          appName: item.appName,
          appBundleIdentifier: item.appBundleIdentifier,
          tabId: item.tabId,
          note: item.note,
          isFavorite: item.isFavorite,
          isPinned: item.isPinned,
          pinnedAt: item.pinnedAt
      )
      store.update(promoted)
      return promoted
  }

}

private enum ClipboardMarkup {
    static func plainText(fromHTML html: String) -> String {
        guard let data = html.data(using: .utf8) else { return html }
        let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
            .documentType: NSAttributedString.DocumentType.html,
            .characterEncoding: String.Encoding.utf8.rawValue
        ]
        if let attributed = try? NSAttributedString(data: data, options: options, documentAttributes: nil) {
            let plain = attributed.string.trimmingCharacters(in: .whitespacesAndNewlines)
            if !plain.isEmpty { return plain }
        }
        return html.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func standaloneURL(in text: String) -> URL? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !value.contains(where: \.isWhitespace) else { return nil }
        let candidate = value.lowercased().hasPrefix("www.") ? "https://\(value)" : value
        guard let url = URL(string: candidate),
              let scheme = url.scheme?.lowercased(),
              ["http", "https", "mailto"].contains(scheme) else {
            return nil
        }
        if scheme != "mailto", url.host == nil { return nil }
        return url
    }
}

