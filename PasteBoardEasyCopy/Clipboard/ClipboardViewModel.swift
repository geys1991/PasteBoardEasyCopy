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
    var onRequestClose: (() -> Void)?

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
        clipboardManager.moveItems(fromTab: id, toTab: "default")
        tabManager.deleteTab(id: id)
        if selectedTabId == id {
            selectedTabId = "default"
        }
    }

    // MARK: - 条目操作

    func copyToClipboard(_ item: ClipboardItem) {
        item.content.write(to: NSPasteboard.general)
        clipboardManager.updateChangeCount()
        onItemCopied?()
    }

    func moveItem(id: UUID, toTab tabId: String) {
        clipboardManager.moveItem(id: id, toTab: tabId)
    }

    func setNote(id: UUID, note: String?) {
        clipboardManager.setNote(id: id, note: note)
    }

    func setFavorite(id: UUID, isFavorite: Bool) {
        clipboardManager.setFavorite(id: id, isFavorite: isFavorite)
    }

    func setPinned(id: UUID, isPinned: Bool) {
        clipboardManager.setPinned(id: id, isPinned: isPinned)
    }

    func removeItem(id: UUID) {
        clipboardManager.removeItem(id: id)
    }

    func clearAll() {
        clipboardManager.clearAll()
    }
}
