//
//  ClipboardViewModel.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import SwiftUI
import Combine

final class ClipboardViewModel: ObservableObject {

    @Published var items: [String] = []

    private var clipboardManager: ClipboardManager
    private var clipboardMonitor: ClipboardMonitor?
    private var cancellables = Set<AnyCancellable>()
    
    // 当复制完成时的回调，用于隐藏面板
    var onItemCopied: (() -> Void)?

    init(manager: ClipboardManager) {
        self.clipboardManager = manager

        // 绑定 ClipboardManager 的数据到 ViewModel
        manager.$items
            .receive(on: RunLoop.main)
            .assign(to: \.items, on: self)
            .store(in: &cancellables)
    }
    
    // 设置 ClipboardMonitor 引用（可选）
    func setClipboardMonitor(_ monitor: ClipboardMonitor?) {
        self.clipboardMonitor = monitor
    }
  
    // 点击 UI 小块复制回剪贴板
    func copyToClipboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        // 更新 changeCount，避免被监控系统再次记录
        clipboardManager.updateChangeCount()
        clipboardMonitor?.updateChangeCount()
        // 通知复制完成，可以隐藏面板
        onItemCopied?()
    }

    // 可选：删除某条历史
    func removeItem(at index: Int) {
        clipboardManager.items.remove(at: index)
    }
  

    // 可选：清空历史
    func clearAll() {
        clipboardManager.items.removeAll()
    }
}

