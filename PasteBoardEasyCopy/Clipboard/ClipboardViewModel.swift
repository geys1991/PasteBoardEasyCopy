//
//  ClipboardViewModel.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import SwiftUI
import Combine
import AppKit

final class ClipboardViewModel: ObservableObject {

    @Published var items: [ClipboardItem] = []
    @Published var selectedTabId: String = "default"
    @Published var tabs: [TabConfig] = []

    private var clipboardManager: ClipboardManager
    private let tabManager = ClipboardTabManager()
    private var cancellables = Set<AnyCancellable>()

    var onItemCopied: (() -> Void)?

    var currentTabItemCount: Int {
        items.filter { $0.tabId == selectedTabId }.count
    }

    init(manager: ClipboardManager) {
        self.clipboardManager = manager

        manager.$items
            .receive(on: RunLoop.main)
            .assign(to: \.items, on: self)
            .store(in: &cancellables)

        tabs = tabManager.tabs
        tabManager.$tabs
            .receive(on: RunLoop.main)
            .assign(to: \.tabs, on: self)
            .store(in: &cancellables)
    }

    // MARK: - Tab 操作

    func addTab(name: String) {
        let newTab = tabManager.addTab(name: name)
        selectedTabId = newTab.id
    }

    func renameTab(id: String, name: String) {
        tabManager.renameTab(id: id, name: name)
    }

    func deleteTab(id: String) {
        for i in 0..<clipboardManager.items.count {
            if clipboardManager.items[i].tabId == id {
                clipboardManager.items[i].tabId = "default"
            }
        }
        tabManager.deleteTab(id: id)
        if selectedTabId == id {
            selectedTabId = "default"
        }
    }

    // MARK: - 条目操作

    func copyToClipboard(_ item: ClipboardItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        switch item.content {
        case .text(let str):
            pasteboard.setString(str, forType: .string)
        case .image(let data):
            pasteboard.setData(data, forType: .png)
        }
        clipboardManager.updateChangeCount()
        onItemCopied?()
    }

    func moveItem(id: UUID, toTab tabId: String) {
        clipboardManager.moveItem(id: id, toTab: tabId)
    }

    func setNote(id: UUID, note: String?) {
        clipboardManager.setNote(id: id, note: note)
    }

    func removeItem(at index: Int) {
        clipboardManager.removeItem(at: index)
    }

    func clearAll() {
        clipboardManager.clearAll()
    }
}
