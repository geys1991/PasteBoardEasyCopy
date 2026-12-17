//
//  FloatingClipboardPanel.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import SwiftUI
import AppKit

private enum BrowserScope: Equatable {
    case history
    case favorites
    case snippets
    case label(String)

    var title: String {
        switch self {
        case .history: return "最近复制"
        case .favorites: return "收藏"
        case .snippets: return "片段"
        case .label: return "标签"
        }
    }
}

private enum HubColor {
    static let primary = Color(red: 0, green: 88 / 255, blue: 188 / 255)
    static let primaryContainer = Color(red: 0, green: 112 / 255, blue: 235 / 255)
    static let onSurface = Color(red: 26 / 255, green: 27 / 255, blue: 31 / 255)
    static let onSurfaceVariant = Color(red: 65 / 255, green: 71 / 255, blue: 85 / 255)
    static let surface = Color(red: 250 / 255, green: 249 / 255, blue: 254 / 255)
    static let surfaceHigh = Color(red: 233 / 255, green: 231 / 255, blue: 237 / 255)
    static let surfaceLow = Color(red: 244 / 255, green: 243 / 255, blue: 248 / 255)
    static let outline = Color(red: 193 / 255, green: 198 / 255, blue: 215 / 255)
    static let tertiary = Color(red: 158 / 255, green: 61 / 255, blue: 0)
    static let secondary = Color(red: 64 / 255, green: 94 / 255, blue: 150 / 255)
}

// MARK: - 主面板

struct FloatingClipboardPanel: View {
    @ObservedObject var viewModel: ClipboardViewModel

    @State private var searchText: String = ""
    @State private var contentTypeFilter: ContentTypeFilter = .all
    @State private var focusedIndex: Int = 0
    @State private var scope: BrowserScope = .history
    @State private var pendingDropItemId: UUID? = nil

    private var filteredItems: [ClipboardItem] {
        var items = viewModel.items

        switch scope {
        case .history:
            items = items.filter { $0.tabId == "default" }
        case .favorites:
            items = items.filter { $0.isFavorite }
        case .snippets:
            items = items.filter { item in
                if let note = item.note { return !note.isEmpty }
                return false
            }
        case .label(let tabId):
            items = items.filter { $0.tabId == tabId }
        }

        if contentTypeFilter != .all {
            items = items.filter { $0.content.kind == contentTypeFilter }
        }

        if !searchText.isEmpty {
            let query = searchText.lowercased()
            items = items.filter { item in
                if let note = item.note, note.lowercased().contains(query) { return true }
                if item.previewText.lowercased().contains(query) { return true }
                return item.appName.lowercased().contains(query)
            }
        }

        return items
    }

    private var headerTitle: String {
        if case .label(let id) = scope,
           let tab = viewModel.tabs.first(where: { $0.id == id }) {
            return tab.name
        }
        return scope.title
    }

    private var customTabs: [TabConfig] {
        viewModel.tabs.filter { $0.id != "default" }
    }

    var body: some View {
        panelShell
    }

    private var panelShell: some View {
        HStack(spacing: 0) {
            sidebar
            mainColumn
        }
        .frame(maxWidth: .infinity, maxHeight: panelHeight)
        .background(BlurView(material: .hudWindow, blendingMode: .behindWindow))
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: panelCornerRadius, style: .continuous))
        .overlay(panelBorder)
        .onKeyPress { press in
            handleKeyPress(press)
        }
    }

    private var panelBorder: some View {
        RoundedRectangle(cornerRadius: panelCornerRadius, style: .continuous)
            .strokeBorder(Color(nsColor: .separatorColor).opacity(0.55), lineWidth: 1)
    }

    private var sidebar: some View {
        SidebarView(
            scope: scope,
            customTabs: customTabs,
            onSelect: selectScope,
            onNewTab: showNewTabAlert,
            onNewTabDrop: handleNewTabDrop,
            onRename: showRenameAlert,
            onDelete: deleteLabel,
            onDropItem: viewModel.moveItem,
            onClear: showClearAlert
        )
    }

    private var mainColumn: some View {
        VStack(spacing: 0) {
            PanelHeader(
                title: headerTitle,
                searchText: $searchText,
                contentTypeFilter: $contentTypeFilter,
                count: filteredItems.count,
                onFilterChange: resetFocus,
                onClose: { viewModel.onRequestClose?() }
            )
            cardScroller
            PanelFooter()
        }
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.28))
    }

    private var cardScroller: some View {
        ScrollViewReader { scrollProxy in
            ScrollView(.horizontal, showsIndicators: false) {
                cardRow
            }
            .frame(height: contentHeight)
            .onChange(of: focusedIndex) { newIndex in
                withAnimation { scrollProxy.scrollTo(newIndex, anchor: .center) }
            }
        }
    }

    private var cardRow: some View {
        HStack(alignment: .center, spacing: 16) {
            if filteredItems.isEmpty {
                Text(emptyMessage)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
                    .frame(height: cardHeight)
            }
            ForEach(Array(filteredItems.enumerated()), id: \.element.id) { index, item in
                card(for: item, index: index)
            }
        }
        .padding(.horizontal, 24)
        .frame(height: contentHeight, alignment: .center)
    }

    private func card(for item: ClipboardItem, index: Int) -> some View {
        ClipboardItemCard(
            item: item,
            isFocused: index == focusedIndex,
            onTap: { viewModel.copyToClipboard(item) },
            onFavorite: { viewModel.setFavorite(id: item.id, isFavorite: !item.isFavorite) },
            onPin: { viewModel.setPinned(id: item.id, isPinned: !item.isPinned) },
            onDelete: { viewModel.removeItem(id: item.id) },
            onNote: { showNoteAlert(for: item) }
        )
        .id(index)
    }

    private func selectScope(_ newScope: BrowserScope) {
        scope = newScope
        focusedIndex = 0
    }

    private func resetFocus() {
        focusedIndex = 0
    }

    private func showClearAlert() {
        guard let window = findPanelWindow() else { return }
        let alert = NSAlert()
        alert.messageText = "清空全部记录？"
        alert.informativeText = "剪贴板历史会被删除，此操作不能撤销。"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "清空")
        alert.addButton(withTitle: "取消")
        alert.beginSheetModal(for: window) { response in
            if response == .alertFirstButtonReturn {
                viewModel.clearAll()
                focusedIndex = 0
            }
        }
    }

    private func deleteLabel(id: String) {
        viewModel.deleteTab(id: id)
        if case .label(let current) = scope, current == id {
            scope = .history
        }
    }

    private var emptyMessage: String {
        switch scope {
        case .history: return "还没有复制记录"
        case .favorites: return "还没有收藏"
        case .snippets: return "给记录加备注后会出现在这里"
        case .label: return "把卡片拖到这个标签"
        }
    }

    private func handleKeyPress(_ press: KeyPress) -> KeyPress.Result {
        switch press.key {
        case .leftArrow:
            focusedIndex = max(0, focusedIndex - 1)
            return .handled
        case .rightArrow:
            focusedIndex = min(max(filteredItems.count - 1, 0), focusedIndex + 1)
            return .handled
        case .return:
            guard focusedIndex < filteredItems.count else { return .handled }
            viewModel.copyToClipboard(filteredItems[focusedIndex])
            return .handled
        case .escape:
            viewModel.onRequestClose?()
            return .handled
        default:
            return .ignored
        }
    }

    private func showNoteAlert(for item: ClipboardItem) {
        guard let window = findPanelWindow() else { return }
        let alert = NSAlert()
        alert.messageText = "编辑备注"
        alert.informativeText = "为这条记录添加备注："
        let textField = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        textField.placeholderString = "例如：张三的手机号"
        textField.stringValue = item.note ?? ""
        alert.accessoryView = textField
        alert.addButton(withTitle: "保存")
        alert.addButton(withTitle: "取消")
        alert.beginSheetModal(for: window) { response in
            if response == .alertFirstButtonReturn {
                let note = textField.stringValue.trimmingCharacters(in: .whitespaces)
                viewModel.setNote(id: item.id, note: note.isEmpty ? nil : note)
            }
        }
    }

    private func findPanelWindow() -> NSWindow? {
        NSApplication.shared.windows.first { $0 is NSPanel }
    }

    private func showNewTabAlert() {
        guard let window = findPanelWindow() else { return }
        let alert = NSAlert()
        alert.messageText = "新建标签"
        alert.informativeText = "输入标签名称："
        let textField = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        textField.placeholderString = "例如：工作"
        alert.accessoryView = textField
        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")
        alert.beginSheetModal(for: window) { response in
            if response == .alertFirstButtonReturn {
                let name = textField.stringValue.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty {
                    viewModel.addTab(name: name)
                    scope = .label(viewModel.selectedTabId)
                    focusedIndex = 0
                }
            }
        }
    }

    private func showRenameAlert(tabId: String, currentName: String) {
        guard let window = findPanelWindow() else { return }
        let alert = NSAlert()
        alert.messageText = "重命名标签"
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
        alert.messageText = "新建标签"
        alert.informativeText = "输入标签名称："
        let textField = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        textField.placeholderString = "例如：工作"
        alert.accessoryView = textField
        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")
        let itemId = pendingDropItemId
        alert.beginSheetModal(for: window) { response in
            if response == .alertFirstButtonReturn {
                let name = textField.stringValue.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty {
                    viewModel.addTab(name: name)
                    scope = .label(viewModel.selectedTabId)
                    if let id = itemId {
                        viewModel.moveItem(id: id, toTab: viewModel.selectedTabId)
                    }
                    focusedIndex = 0
                }
            }
        }
        pendingDropItemId = nil
    }
}

// MARK: - 侧边栏

private struct SidebarView: View {
    let scope: BrowserScope
    let customTabs: [TabConfig]
    let onSelect: (BrowserScope) -> Void
    let onNewTab: () -> Void
    let onNewTabDrop: ([NSItemProvider]) -> Void
    let onRename: (String, String) -> Void
    let onDelete: (String) -> Void
    let onDropItem: (UUID, String) -> Void
    let onClear: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [HubColor.primary, HubColor.primaryContainer],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                }
                .frame(width: 32, height: 32)
                .shadow(color: HubColor.primary.opacity(0.35), radius: 6, y: 3)

                VStack(alignment: .leading, spacing: 1) {
                    Text("剪贴板")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.primary)
                    Text("管理")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(1.4)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 22)
            .padding(.bottom, 22)

            VStack(spacing: 2) {
                SidebarNavRow(icon: "clock.arrow.circlepath", title: "历史", isSelected: scope == .history) {
                    onSelect(.history)
                }
                SidebarNavRow(icon: "star", title: "收藏", isSelected: scope == .favorites) {
                    onSelect(.favorites)
                }
                SidebarNavRow(icon: "note.text", title: "片段", isSelected: scope == .snippets) {
                    onSelect(.snippets)
                }
            }
            .padding(.horizontal, 12)

            Text("标签")
                .font(.system(size: 9, weight: .bold))
                .tracking(1.6)
                .foregroundColor(.secondary)
                .padding(.horizontal, 24)
                .padding(.top, 22)
                .padding(.bottom, 6)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 2) {
                    ForEach(Array(customTabs.enumerated()), id: \.element.id) { index, tab in
                        SidebarNavRow(
                            icon: "tag.fill",
                            title: tab.name,
                            isSelected: scope == .label(tab.id),
                            iconColor: index.isMultiple(of: 2) ? HubColor.tertiary : HubColor.secondary,
                            onTap: { onSelect(.label(tab.id)) },
                            onDrop: { onDropItem($0, tab.id) },
                            onRename: { onRename(tab.id, tab.name) },
                            onDelete: { onDelete(tab.id) }
                        )
                    }
                    SidebarNavRow(icon: "plus", title: "新建标签", isSelected: false, onTap: onNewTab, onDropProviders: onNewTabDrop)
                }
                .padding(.horizontal, 12)
            }

            Spacer(minLength: 8)

            SidebarNavRow(icon: "trash", title: "清空记录", isSelected: false, onTap: onClear)
                .padding(.horizontal, 12)
            SidebarNavRow(icon: "gearshape", title: "设置", isSelected: false, onTap: {})
                .padding(.horizontal, 12)
                .padding(.bottom, 16)
        }
        .frame(width: sidebarWidth)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.22))
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color(nsColor: .separatorColor).opacity(0.45))
                .frame(width: 1)
        }
    }
}

private struct SidebarNavRow: View {
    let icon: String
    let title: String
    let isSelected: Bool
    var iconColor: Color? = nil
    let onTap: () -> Void
    var onDrop: ((UUID) -> Void)? = nil
    var onDropProviders: (([NSItemProvider]) -> Void)? = nil
    var onRename: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(iconColor ?? (isSelected ? Color.accentColor : Color.secondary))
                .frame(width: 18)
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .tracking(0.6)
                .foregroundColor(isSelected ? Color.accentColor : Color.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.16) : (isHovering ? Color.primary.opacity(0.06) : Color.clear))
        )
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .onTapGesture { onTap() }
        .onDrop(of: ["public.utf8-plain-text"], isTargeted: nil) { providers in
            if let onDropProviders {
                onDropProviders(providers)
                return true
            }
            guard onDrop != nil else { return false }
            handleDrop(providers: providers)
            return true
        }
        .contextMenu {
            if onRename != nil || onDelete != nil {
                if let onRename {
                    Button("重命名", action: onRename)
                }
                if let onDelete {
                    Button("删除", action: onDelete)
                }
            }
        }
    }

    private func handleDrop(providers: [NSItemProvider]) {
        for provider in providers {
            provider.loadItem(forTypeIdentifier: "public.utf8-plain-text", options: nil) { data, _ in
                if let data = data as? Data,
                   let uuidString = String(data: data, encoding: .utf8),
                   let uuid = UUID(uuidString: uuidString) {
                    DispatchQueue.main.async { onDrop?(uuid) }
                }
            }
        }
    }
}

// MARK: - 搜索框

struct SearchTextField: NSViewRepresentable {
    @Binding var text: String
    var placeholder: String = "搜索..."

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.placeholderString = placeholder
        field.font = .systemFont(ofSize: 12)
        field.isBordered = false
        field.drawsBackground = false
        field.backgroundColor = .clear
        field.focusRingType = .none
        field.textColor = .labelColor
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
        nsView.textColor = .labelColor
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: SearchTextField
        init(_ parent: SearchTextField) { self.parent = parent }

        func controlTextDidChange(_ obj: Notification) {
            if let field = obj.object as? NSTextField {
                parent.text = field.stringValue
            }
        }
    }
}

// MARK: - 标题栏

private struct PanelHeader: View {
    let title: String
    @Binding var searchText: String
    @Binding var contentTypeFilter: ContentTypeFilter
    let count: Int
    let onFilterChange: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 20, weight: .heavy))
                .foregroundColor(.primary)

            Text("\(count) 条")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.primary.opacity(0.08)))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(ContentTypeFilter.allCases, id: \.self) { filter in
                        Button {
                            contentTypeFilter = filter
                            onFilterChange()
                        } label: {
                            Text(filter.label)
                                .font(.system(size: 10, weight: contentTypeFilter == filter ? .bold : .medium))
                                .foregroundColor(contentTypeFilter == filter ? Color.white : Color.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule().fill(contentTypeFilter == filter ? Color.accentColor : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxWidth: 280)

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                SearchTextField(text: $searchText, placeholder: "搜索...")
                    .frame(height: 18)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(width: 220)
            .background(Capsule().fill(Color.primary.opacity(0.08)))

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.black.opacity(0.001)))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 32)
        .frame(height: headerHeight)
    }
}

// MARK: - 底部栏

private struct PanelFooter: View {
    var body: some View {
        HStack(spacing: 22) {
            footerHint(keys: "← →", label: "选择")
            footerHint(keys: "↵", label: "复制")
            Spacer()
        }
        .padding(.horizontal, 32)
        .frame(height: footerHeight)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.35))
    }

    private func footerHint(keys: String, label: String) -> some View {
        HStack(spacing: 6) {
            Text(keys)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(.secondary)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(0.08)))
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - 卡片

private let cardWidth: CGFloat = 260
private let cardHeight: CGFloat = 196

private struct ClipboardItemCard: View {
    let item: ClipboardItem
    var isFocused: Bool = false
    let onTap: () -> Void
    let onFavorite: () -> Void
    let onPin: () -> Void
    let onDelete: () -> Void
    var onNote: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovering = false

    private var timeString: String {
        let interval = Date().timeIntervalSince(item.timestamp)
        if interval < 60 { return "刚刚" }
        if interval < 3600 { return "\(Int(interval / 60))分钟前" }
        if interval < 86400 { return "\(Int(interval / 3600))小时前" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        return formatter.string(from: item.timestamp)
    }

    private var looksLikeCode: Bool {
        guard let text = item.text else { return false }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.contains("\n") else { return false }
        return trimmed.contains("{") || trimmed.contains("func ") || trimmed.contains("const ") || trimmed.contains("class ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                if let icon = item.appIcon {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 22, height: 22)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                } else {
                    Image(systemName: "app.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .frame(width: 22, height: 22)
                }
                Text(item.appName.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.4)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(item.content.kind.label)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color.primary.opacity(0.08)))
                if item.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.accentColor)
                }
                Spacer(minLength: 4)
                Text(timeString)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)

            contentBody
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .clipped()
                .contentShape(Rectangle())
                .onTapGesture(perform: onTap)

            HStack {
                Button(action: onFavorite) {
                    Image(systemName: item.isFavorite ? "star.fill" : "star")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(item.isFavorite ? Color.accentColor : Color.secondary)
                        .frame(width: 26, height: 26)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.primary.opacity(isHovering || item.isFavorite ? 0.08 : 0))
                        )
                }
                .buttonStyle(.plain)
                .opacity(isHovering || isFocused || item.isFavorite ? 1 : 0)

                Button(action: onPin) {
                    Image(systemName: item.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(item.isPinned ? Color.accentColor : Color.secondary)
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .opacity(isHovering || isFocused || item.isPinned ? 1 : 0)

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .opacity(isHovering || isFocused ? 1 : 0)

                if let note = item.note, !note.isEmpty {
                    Text(note)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.accentColor)
                        .lineLimit(1)
                }

                Spacer()

                Button(action: onTap) {
                    Text("复制")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.accentColor)
                }
                .buttonStyle(.plain)
                .opacity(isHovering || isFocused ? 1 : 0)
            }
        }
        .padding(14)
        .frame(width: cardWidth, height: cardHeight, alignment: .top)
        .fixedSize()
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(cardBackground)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isFocused ? Color.accentColor : Color.primary.opacity(colorScheme == .dark ? 0.16 : 0.08), lineWidth: isFocused ? 2 : 1)
        )
        .shadow(color: Color.black.opacity(isHovering ? 0.28 : 0.16), radius: isHovering ? 12 : 6, y: isHovering ? 6 : 2)
        .offset(y: isHovering ? -4 : 0)
        .animation(.easeOut(duration: 0.18), value: isHovering)
        .onHover { isHovering = $0 }
        .onDrag { NSItemProvider(object: item.id.uuidString as NSString) }
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contextMenu {
            Button(item.isPinned ? "取消置顶" : "置顶", action: onPin)
            Button(item.isFavorite ? "取消收藏" : "收藏", action: onFavorite)
            Button("备注...") { onNote?() }
            Divider()
            Button("删除", role: .destructive, action: onDelete)
        }
    }

    private var cardBackground: Color {
        colorScheme == .dark ? Color(white: 0.2) : Color.white
    }

    @ViewBuilder
    private var contentBody: some View {
        if case .image(let data) = item.content, let nsImage = NSImage(data: data) {
            Image(nsImage: nsImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        } else if looksLikeCode, let text = item.text {
            Text(text)
                .font(.system(size: 11, weight: .regular, design: .monospaced))
                .foregroundColor(Color(red: 0.86, green: 0.89, blue: 0.94))
                .lineLimit(6)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(red: 0.06, green: 0.09, blue: 0.16))
                )
        } else if case .color(let hex) = item.content {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(nsColor: NSColor(clipboardHex: hex) ?? .gray))
                    .frame(width: 36, height: 36)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                    )
                Text(hex)
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundColor(.primary)
            }
        } else if case .file(let paths) = item.content {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(paths.prefix(4).enumerated()), id: \.offset) { _, path in
                    Text((path as NSString).lastPathComponent)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                }
                if paths.count > 4 {
                    Text("还有 \(paths.count - 4) 个")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }
        } else {
            Text(item.previewText)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.primary)
                .lineLimit(5)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}
