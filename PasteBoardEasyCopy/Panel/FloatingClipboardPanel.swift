//
//  FloatingClipboardPanel.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import SwiftUI
import AppKit

let tabBarHeight: CGFloat = 40      // tab 标签栏高度
let infoAreaWidth: CGFloat = 60     // 右侧信息区宽度
let tabChipHeight: CGFloat = 28     // 单个 tab 标签高度

struct FloatingClipboardPanel: View {
    @ObservedObject var viewModel: ClipboardViewModel   // 由 ViewModel 提供 items

    var body: some View {
        VStack(spacing: 0) {
            // 工具栏
            HStack(spacing: 0) {
                // 左侧：横向滚动的 tab 标签栏
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(viewModel.tabs) { tab in
                            TabChip(
                                name: tab.name,
                                isSelected: tab.id == viewModel.selectedTabId,
                                onTap: { viewModel.selectedTabId = tab.id },
                                onDropItem: { itemId in
                                    viewModel.moveItem(id: itemId, toTab: tab.id)
                                },
                                isDefault: tab.id == "default",
                                renameAction: {
                                    showRenameAlert(tabId: tab.id, currentName: tab.name)
                                },
                                deleteAction: {
                                    viewModel.deleteTab(id: tab.id)
                                }
                            )
                        }

                        // + 新建按钮
                        Button(action: { showNewTabAlert() }) {
                            Image(systemName: "plus")
                                .font(.system(size: 12, weight: .medium))
                                .frame(width: 24, height: tabChipHeight)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(Color(white: 0.9))
                                )
                        }
                        .buttonStyle(.plain)
                        .onDrop(of: ["public.utf8-plain-text"], isTargeted: nil) { providers in
                            handleNewTabDrop(providers: providers)
                            return true
                        }
                    }
                    .padding(.horizontal, 12)
                }

                // 右侧：固定信息区
                HStack(spacing: 8) {
                    Text("\(viewModel.currentTabItemCount)条")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 12)
            }
            .frame(height: toolBarHeight)
            .background(Color(white: 0.95))

            // 内容区域
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(viewModel.items.filter { $0.tabId == viewModel.selectedTabId }) { item in
                        ClipboardItemCard(item: item) {
                            viewModel.copyToClipboard(item)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .frame(height: contentViewHeight)
        }
        .frame(maxWidth: .infinity, maxHeight: panelHeight)
        .background(Color(white: 0.99))
        .cornerRadius(12)
        .shadow(radius: 4)
    }

    // MARK: - Alert Helpers

    @State private var pendingDropItemId: UUID? = nil

    private func findPanelWindow() -> NSWindow? {
        NSApplication.shared.windows.first { $0 is NSPanel }
    }

    private func showNewTabAlert() {
        guard let window = findPanelWindow() else { return }
        let alert = NSAlert()
        alert.messageText = "新建分类"
        alert.informativeText = "输入分类名称："
        let textField = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        textField.placeholderString = "分类名称"
        alert.accessoryView = textField
        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")
        alert.beginSheetModal(for: window) { response in
            if response == .alertFirstButtonReturn {
                let name = textField.stringValue.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty {
                    viewModel.addTab(name: name)
                }
            }
        }
    }

    private func showRenameAlert(tabId: String, currentName: String) {
        guard let window = findPanelWindow() else { return }
        let alert = NSAlert()
        alert.messageText = "重命名分类"
        alert.informativeText = "输入新名称："
        let textField = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        textField.stringValue = currentName
        alert.accessoryView = textField
        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")
        alert.beginSheetModal(for: window) { response in
            if response == .alertFirstButtonReturn {
                let name = textField.stringValue.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty {
                    viewModel.renameTab(id: tabId, name: name)
                }
            }
        }
    }

    private func handleNewTabDrop(providers: [NSItemProvider]) {
        guard let provider = providers.first else { return }
        provider.loadItem(forTypeIdentifier: "public.utf8-plain-text", options: nil) { data, _ in
            if let data = data as? Data,
               let uuidString = String(data: data, encoding: .utf8),
               let uuid = UUID(uuidString: uuidString) {
                DispatchQueue.main.async {
                    pendingDropItemId = uuid
                    showNewTabAlertWithItem()
                }
            }
        }
    }

    private func showNewTabAlertWithItem() {
        guard let window = findPanelWindow() else { return }
        let alert = NSAlert()
        alert.messageText = "新建分类"
        alert.informativeText = "输入分类名称："
        let textField = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        textField.placeholderString = "分类名称"
        alert.accessoryView = textField
        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")
        let itemId = pendingDropItemId
        alert.beginSheetModal(for: window) { response in
            if response == .alertFirstButtonReturn {
                let name = textField.stringValue.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty {
                    viewModel.addTab(name: name)
                    if let id = itemId {
                        viewModel.moveItem(id: id, toTab: viewModel.selectedTabId)
                    }
                }
            }
        }
        pendingDropItemId = nil
    }
}

struct TabChip: View {
    let name: String
    let isSelected: Bool
    let onTap: () -> Void
    var onDropItem: ((UUID) -> Void)?
    var isDefault: Bool = false
    var renameAction: (() -> Void)?
    var deleteAction: (() -> Void)?

    @State private var isHovering = false

    var body: some View {
        Text(name)
            .font(.system(size: 12, weight: isSelected ? .medium : .regular))
            .foregroundColor(isSelected ? .white : .primary)
            .padding(.horizontal, 10)
            .frame(height: tabChipHeight)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Color.accentColor : (isHovering ? Color(white: 0.85) : Color(white: 0.9)))
            )
            .onHover { isHovering = $0 }
            .onTapGesture { onTap() }
            .onDrop(of: ["public.utf8-plain-text"], isTargeted: nil) { providers in
                handleDrop(providers: providers)
            }
            .contextMenu {
                if !isDefault {
                    Button("重命名") {
                        renameAction?()
                    }
                    Button("删除") {
                        deleteAction?()
                    }
                }
            }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            provider.loadItem(forTypeIdentifier: "public.utf8-plain-text", options: nil) { data, _ in
                if let data = data as? Data,
                   let uuidString = String(data: data, encoding: .utf8),
                   let uuid = UUID(uuidString: uuidString) {
                    DispatchQueue.main.async {
                        onDropItem?(uuid)
                    }
                }
            }
        }
        return true
    }
}

struct ClipboardItemCard: View {
    let item: ClipboardItem
    let onTap: () -> Void
    @State private var isHovering = false
    @State private var isSelected = false
    
    // 格式化时间显示
    private var timeString: String {
        let formatter = DateFormatter()
        let now = Date()
        let timeInterval = now.timeIntervalSince(item.timestamp)
        
        if timeInterval < 60 {
            return "刚刚"
        } else if timeInterval < 3600 {
            let minutes = Int(timeInterval / 60)
            return "\(minutes)分钟前"
        } else if timeInterval < 86400 {
            let hours = Int(timeInterval / 3600)
            return "\(hours)小时前"
        } else {
            formatter.dateFormat = "MM-dd HH:mm"
            return formatter.string(from: item.timestamp)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 顶部：应用图标和名称（固定高度）
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    // 应用图标
                    if let icon = item.appIcon {
                        Image(nsImage: icon)
                            .resizable()
                            .frame(width: 20, height: 20)
                            .cornerRadius(4)
                    } else {
                        // 默认图标
                        Image(systemName: "app.fill")
                            .resizable()
                            .frame(width: 20, height: 20)
                            .foregroundColor(.gray)
                    }
                    
                    // 应用名称
                    Text(item.appName)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    
                    Spacer()
                    
                    // 时间
                    Text(timeString)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                .frame(height: 28)  // 固定头部高度
                .padding(.horizontal, 12)
                .padding(.top, 12)
                
                Divider()
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
            }
            .frame(height: 40)  // 固定顶部区域总高度（28 + 8 + 4）
            
            // 文本内容区域（占据剩余空间）
            Text(item.text)
                .font(.system(size: 13))
                .lineLimit(6)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
        }
        .frame(width: 260, height: 160)
        .background(
            Group {
                if isSelected {
                    Color(white: 0.91)  // 选中时：比默认颜色更深
                } else if isHovering {
                    Color(white: 0.96)  // 悬停时：更深一些
                } else {
                    Color(white: 0.99)  // 默认：更浅，接近纯白色
                }
            }
        )
        .cornerRadius(8)
        .shadow(
            color: isHovering ? Color.black.opacity(0.15) : Color.black.opacity(0.08),
            radius: isHovering ? 2 : 1,
            x: 0,
            y: isHovering ? 2 : 1
        )  // 悬停时阴影更深
        .scaleEffect(isSelected ? 0.95 : 1.0)  // 点击时的缩放效果
        .animation(.easeInOut(duration: 0.15), value: isSelected)
        .onHover { hovering in
            isHovering = hovering
        }
        .onDrag {
            NSItemProvider(object: item.id.uuidString as NSString)
        }
        .onTapGesture {
            // 触发选中动画
            isSelected = true
            // 执行复制操作
            onTap()
            // 恢复状态
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                isSelected = false
            }
        }
    }
}

