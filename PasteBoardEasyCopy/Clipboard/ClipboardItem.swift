//
//  ClipboardItem.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import Foundation
import AppKit

struct ClipboardItem: Identifiable, Equatable {
    let id: UUID
    let text: String
    let timestamp: Date
    let appName: String
    let appBundleIdentifier: String?
    var tabId: String

    // 应用图标（延迟加载）
    var appIcon: NSImage? {
        guard let bundleId = appBundleIdentifier else { return nil }
        return AppIconHelper.getIcon(forBundleIdentifier: bundleId)
    }

    init(text: String, timestamp: Date = Date(), appName: String, appBundleIdentifier: String?, tabId: String = "default") {
        self.id = UUID()
        self.text = text
        self.timestamp = timestamp
        self.appName = appName
        self.appBundleIdentifier = appBundleIdentifier
        self.tabId = tabId
    }
    
    static func == (lhs: ClipboardItem, rhs: ClipboardItem) -> Bool {
        return lhs.id == rhs.id
    }
}

// 辅助类：获取应用图标
class AppIconHelper {
    static func getIcon(forBundleIdentifier bundleId: String) -> NSImage? {
        // 通过 bundle identifier 获取应用路径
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

