//
//  ClipboardItem.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import Foundation
import AppKit

enum ClipboardContent: Equatable {
    case text(String)
    case image(Data)
}

struct ClipboardItem: Identifiable, Equatable {
    let id: UUID
    let content: ClipboardContent
    let timestamp: Date
    let appName: String
    let appBundleIdentifier: String?
    var tabId: String
    var note: String?

    var text: String? {
        if case .text(let str) = content { return str }
        return nil
    }

    var imageData: Data? {
        if case .image(let data) = content { return data }
        return nil
    }

    var appIcon: NSImage? {
        guard let bundleId = appBundleIdentifier else { return nil }
        return AppIconHelper.getIcon(forBundleIdentifier: bundleId)
    }

    init(id: UUID = UUID(), content: ClipboardContent, timestamp: Date = Date(), appName: String, appBundleIdentifier: String?, tabId: String = "default", note: String? = nil) {
        self.id = id
        self.content = content
        self.timestamp = timestamp
        self.appName = appName
        self.appBundleIdentifier = appBundleIdentifier
        self.tabId = tabId
        self.note = note
    }

    static func == (lhs: ClipboardItem, rhs: ClipboardItem) -> Bool {
        return lhs.id == rhs.id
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
