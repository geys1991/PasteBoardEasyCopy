//
//  ClipboardItem.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import Foundation
import AppKit

enum ContentTypeFilter: CaseIterable {
    case all
    case text
    case image
    case file
    case link
    case richText
    case html
    case color

    var label: String {
        switch self {
        case .all: return "全部"
        case .text: return "文本"
        case .image: return "图片"
        case .file: return "文件"
        case .link: return "链接"
        case .richText: return "富文本"
        case .html: return "HTML"
        case .color: return "颜色"
        }
    }
}

enum ClipboardContent: Equatable {
    case text(String)
    case image(Data)
    case file([String])
    case link(URL)
    case richText(rtf: Data, plain: String)
    case html(html: String, plain: String)
    case color(String)

    var kind: ContentTypeFilter {
        switch self {
        case .text: return .text
        case .image: return .image
        case .file: return .file
        case .link: return .link
        case .richText: return .richText
        case .html: return .html
        case .color: return .color
        }
    }

    var previewText: String {
        switch self {
        case .text(let value):
            return value
        case .image:
            return ""
        case .file(let paths):
            return paths.map { ($0 as NSString).lastPathComponent }.joined(separator: " ")
        case .link(let url):
            return url.absoluteString
        case .richText(_, let plain), .html(_, let plain):
            return plain
        case .color(let hex):
            return hex
        }
    }
}

struct ClipboardItem: Identifiable, Equatable {
    let id: UUID
    let content: ClipboardContent
    var timestamp: Date
    let appName: String
    let appBundleIdentifier: String?
    var tabId: String
    var note: String?
    var isFavorite: Bool
    var isPinned: Bool
    var pinnedAt: Date?

    var text: String? {
        if case .text(let str) = content { return str }
        return nil
    }

    var previewText: String {
        content.previewText
    }

    var imageData: Data? {
        if case .image(let data) = content { return data }
        return nil
    }

    var appIcon: NSImage? {
        guard let bundleId = appBundleIdentifier else { return nil }
        return AppIconHelper.getIcon(forBundleIdentifier: bundleId)
    }

    init(id: UUID = UUID(), content: ClipboardContent, timestamp: Date = Date(), appName: String, appBundleIdentifier: String?, tabId: String = "default", note: String? = nil, isFavorite: Bool = false, isPinned: Bool = false, pinnedAt: Date? = nil) {
        self.id = id
        self.content = content
        self.timestamp = timestamp
        self.appName = appName
        self.appBundleIdentifier = appBundleIdentifier
        self.tabId = tabId
        self.note = note
        self.isFavorite = isFavorite
        self.isPinned = isPinned
        self.pinnedAt = pinnedAt
    }

    static func displayOrder(_ lhs: ClipboardItem, _ rhs: ClipboardItem) -> Bool {
        if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
        if lhs.isPinned {
            return (lhs.pinnedAt ?? .distantPast) > (rhs.pinnedAt ?? .distantPast)
        }
        return lhs.timestamp > rhs.timestamp
    }

    static func == (lhs: ClipboardItem, rhs: ClipboardItem) -> Bool {
        return lhs.id == rhs.id
    }
}

extension NSColor {
    var clipboardHex: String {
        guard let rgb = usingColorSpace(.sRGB) else { return "#000000" }
        let red = Int((rgb.redComponent * 255).rounded())
        let green = Int((rgb.greenComponent * 255).rounded())
        let blue = Int((rgb.blueComponent * 255).rounded())
        return String(format: "#%02X%02X%02X", red, green, blue)
    }

    convenience init?(clipboardHex hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let number = Int(value, radix: 16) else { return nil }
        self.init(
            srgbRed: CGFloat((number >> 16) & 0xFF) / 255,
            green: CGFloat((number >> 8) & 0xFF) / 255,
            blue: CGFloat(number & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension ClipboardContent {
    func write(to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        switch self {
        case .text(let value):
            pasteboard.setString(value, forType: .string)
        case .image(let data):
            pasteboard.setData(data, forType: .png)
        case .file(let paths):
            pasteboard.writeObjects(paths.map { URL(fileURLWithPath: $0) as NSURL })
        case .link(let url):
            let item = NSPasteboardItem()
            item.setString(url.absoluteString, forType: .URL)
            item.setString(url.absoluteString, forType: .string)
            pasteboard.writeObjects([item])
        case .richText(let rtf, let plain):
            let item = NSPasteboardItem()
            item.setData(rtf, forType: .rtf)
            item.setString(plain, forType: .string)
            pasteboard.writeObjects([item])
        case .html(let html, let plain):
            let item = NSPasteboardItem()
            item.setString(html, forType: .html)
            item.setString(plain, forType: .string)
            pasteboard.writeObjects([item])
        case .color(let hex):
            let color = NSColor(clipboardHex: hex) ?? .black
            color.write(to: pasteboard)
            pasteboard.addTypes([.string], owner: nil)
            pasteboard.setString(hex, forType: .string)
        }
    }
}

class AppIconHelper {
    static func getIcon(forBundleIdentifier bundleId: String) -> NSImage? {
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
            return NSWorkspace.shared.icon(forFile: appURL.path)
        }
        return nil
    }

    static func getCurrentAppInfo() -> (name: String, bundleId: String?) {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            return ("Unknown", nil)
        }
        let appName = app.localizedName ?? "Unknown"
        let bundleId = app.bundleIdentifier
        return (appName, bundleId)
    }
}
