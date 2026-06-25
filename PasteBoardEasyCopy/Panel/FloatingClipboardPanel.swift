//
//  FloatingClipboardPanel.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import SwiftUI
import AppKit

// MARK: - 类型筛选

enum ContentTypeFilter: CaseIterable {
    case all
    case text
    case image

    var label: String {
        switch self {
        case .all: return "全部"
        case .text: return "文本"
        case .image: return "图片"
        }
    }
}

// MARK: - 主面板

struct FloatingClipboardPanel: View {
    @ObservedObject var viewModel: ClipboardViewModel

    // 搜索 & 筛选
    @State private var searchText: String = ""
    @State private var contentTypeFilter: ContentTypeFilter = .all

    // 键盘导航
    @State private var focusedIndex: Int = 0

    // 拖拽新建
    @State private var pendingDropItemId: UUID? = nil

    private var filteredItems: [ClipboardItem] {
        var items = viewModel.items.filter { $0.tabId == viewModel.selectedTabId }

        switch contentTypeFilter {
        case .text:
            items = items.filter { if case .text = $0.content { return true }; return false }
        case .image:
            items = items.filter { if case .image = $0.content { return true }; return false }
        case .all:
            break
        }

        if !searchText.isEmpty {
            let query = searchText.lowercased()
            items = items.filter { item in
                if case .text(let str) = item.content {
                    return str.lowercased().contains(query)
                }
                return item.appName.lowercased().contains(query)
            }
        }

        return items
    }

    var body: some View {
        HStack(spacing: 0) {
            // 左侧：侧边栏
            SidebarView(viewModel: viewModel,
                        onNewTab: { showNewTabAlert() },
                        onNewTabDrop: { handleNewTabDrop(providers: $0) },
                        onRename: { id, name in showRenameAlert(tabId: id, currentName: name) })

            // 右侧：主区域
            VStack(spacing: 0) {
                // 标题栏：搜索 + 类型筛选
                PanelHeader(
                    searchText: $searchText,
                    contentTypeFilter: $contentTypeFilter,
                    count: filteredItems.count,
                    onFilterChange: { focusedIndex = 0 }
                )

                // 内容区
                ScrollViewReader { scrollProxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(Array(filteredItems.enumerated()), id: \.element.id) { index, item in
                                ClipboardItemCard(
                                    item: item,
                                    isFocused: index == focusedIndex,
                                    onTap: { viewModel.copyToClipboard(item) },
                                    onNote: { showNoteAlert(for: item) }
                                )
                                .id(index)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                    .frame(height: contentHeight)
                    .onChange(of: focusedIndex) { newIndex in
                        withAnimation {
                            scrollProxy.scrollTo(newIndex, anchor: .center)
                        }
                    }
                }

                // 底部栏
                PanelFooter()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: panelHeight)
        .background(BlurView(material: .sidebar, blendingMode: .behindWindow))
        .cornerRadius(20)
        .shadow(color: Color.black.opacity(0.2), radius: 20, x: 0, y: -4)
        .onKeyPress { press in
            handleKeyPress(press)
        }
    }

    // MARK: - Keyboard

    private func handleKeyPress(_ press: KeyPress) -> KeyPress.Result {
        switch press.key {
        case .leftArrow:
            focusedIndex = max(0, focusedIndex - 1)
            return .handled
        case .rightArrow:
            focusedIndex = min(filteredItems.count - 1, focusedIndex + 1)
            return .handled
        case .return:
            guard focusedIndex < filteredItems.count else { return .handled }
            viewModel.copyToClipboard(filteredItems[focusedIndex])
            return .handled
        case .escape:
            findPanelWindow()?.orderOut(nil)
            return .handled
        default:
            return .ignored
        }
    }

    // MARK: - Note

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

    // MARK: - Alert Helpers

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

// MARK: - 侧边栏

struct SidebarView: View {
    @ObservedObject var viewModel: ClipboardViewModel
    let onNewTab: () -> Void
    let onNewTabDrop: ([NSItemProvider]) -> Void
    let onRename: (String, String) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "doc.on.clipboard")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.accentColor)
                    .frame(width: 24, height: 24)
                Text("Clipboard")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.primary)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 12)

            Divider()
                .padding(.horizontal, 12)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 2) {
                    ForEach(viewModel.tabs) { tab in
                        SidebarRow(
                            name: tab.name,
                            isSelected: tab.id == viewModel.selectedTabId,
                            isDefault: tab.id == "default",
                            onTap: { viewModel.selectedTabId = tab.id },
                            onDrop: { itemId in
                                viewModel.moveItem(id: itemId, toTab: tab.id)
                            },
                            onRename: { onRename(tab.id, tab.name) },
                            onDelete: { viewModel.deleteTab(id: tab.id) }
                        )
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
            }

            Divider()
                .padding(.horizontal, 12)

            VStack(spacing: 4) {
                SidebarActionRow(
                    icon: "plus",
                    label: "新建分类",
                    onTap: onNewTab,
                    onDrop: onNewTabDrop
                )
                SidebarActionRow(
                    icon: "gearshape",
                    label: "设置",
                    onTap: { /* 预留 */ },
                    onDrop: nil
                )
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
        }
        .frame(width: sidebarWidth)
        .background(Color.white.opacity(0.3))
    }
}

struct SidebarRow: View {
    let name: String
    let isSelected: Bool
    let isDefault: Bool
    let onTap: () -> Void
    let onDrop: ((UUID) -> Void)?
    let onRename: (() -> Void)?
    let onDelete: (() -> Void)?

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(isSelected ? Color.accentColor : Color.secondary.opacity(0.4))
                .frame(width: 6, height: 6)
            Text(name)
                .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                .foregroundColor(isSelected ? .primary : .secondary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer()
            if isSelected {
                Text("\(Image(systemName: "chevron.right"))")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isSelected
                      ? Color.accentColor.opacity(0.12)
                      : (isHovering ? Color.primary.opacity(0.06) : Color.clear))
        )
        .onHover { isHovering = $0 }
        .onTapGesture { onTap() }
        .onDrop(of: ["public.utf8-plain-text"], isTargeted: nil) { providers in
            handleDrop(providers: providers)
        }
        .contextMenu {
            if !isDefault {
                Button("重命名") { onRename?() }
                Button("删除") { onDelete?() }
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
                        onDrop?(uuid)
                    }
                }
            }
        }
        return true
    }
}

struct SidebarActionRow: View {
    let icon: String
    let label: String
    let onTap: () -> Void
    let onDrop: (([NSItemProvider]) -> Void)?

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .frame(width: 16, height: 16)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isHovering ? Color.primary.opacity(0.06) : Color.clear)
        )
        .onHover { isHovering = $0 }
        .onTapGesture { onTap() }
        .onDrop(of: ["public.utf8-plain-text"], isTargeted: nil) { providers in
            onDrop?(providers)
            return true
        }
    }
}

// MARK: - 搜索框（原生 NSTextField，支持 non-activating panel）

struct SearchTextField: NSViewRepresentable {
    @Binding var text: String
    var placeholder: String = "搜索..."

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.placeholderString = placeholder
        field.font = .systemFont(ofSize: 12)
        field.isBordered = false
        field.backgroundColor = .clear
        field.focusRingType = .none
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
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

// MARK: - 标题栏（搜索 + 类型筛选）

struct PanelHeader: View {
  @Binding var searchText: String
  @Binding var contentTypeFilter: ContentTypeFilter
  let count: Int
  let onFilterChange: () -> Void

  var body: some View {
    HStack(spacing: 12) {
      // 搜索框
      HStack(spacing: 6) {
        Image(systemName: "magnifyingglass")
          .foregroundColor(.secondary)
          .font(.system(size: 11))
        SearchTextField(text: $searchText)
          .frame(height: 20)
      }
      .padding(.horizontal, 10)
      .padding(.vertical, 5)
      .background(
        RoundedRectangle(cornerRadius: 6)
          .fill(Color.primary.opacity(0.06))
      )

      // 类型筛选
      ForEach(ContentTypeFilter.allCases, id: \.self) { filter in
        Button(action: {
          contentTypeFilter = filter
          onFilterChange()
        }) {
          Text(filter.label)
            .font(.system(size: 10, weight: contentTypeFilter == filter ? .semibold : .regular))
            .foregroundColor(contentTypeFilter == filter ? .white : .secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
              RoundedRectangle(cornerRadius: 5)
                .fill(contentTypeFilter == filter ? Color.accentColor : Color.clear)
            )
        }
        .buttonStyle(.plain)
      }

      Spacer()

      // 条目数
      Text("\(count) ITEMS")
        .font(.system(size: 9, weight: .bold))
        .foregroundColor(.secondary)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(
          RoundedRectangle(cornerRadius: 4)
            .fill(Color.secondary.opacity(0.12))
        )
    }
    .padding(.horizontal, 20)
    .frame(height: headerHeight)
  }
}

// MARK: - 底部栏

struct PanelFooter: View {
    var body: some View {
        HStack(spacing: 20) {
            HStack(spacing: 6) {
                Text("⌘V")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.secondary.opacity(0.1))
                    )
                Text("粘贴上次")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
            HStack(spacing: 6) {
                Text("← →")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.secondary.opacity(0.1))
                    )
                Text("选择  ↵粘贴")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .frame(height: footerHeight)
        .background(Color.white.opacity(0.2))
    }
}

// MARK: - 卡片

struct ClipboardItemCard: View {
    let item: ClipboardItem
    var isFocused: Bool = false
    let onTap: () -> Void
    var onNote: (() -> Void)? = nil
    @State private var isHovering = false
    @State private var isSelected = false

    private var timeString: String {
        let formatter = DateFormatter()
        let now = Date()
        let timeInterval = now.timeIntervalSince(item.timestamp)
        if timeInterval < 60 {
            return "刚刚"
        } else if timeInterval < 3600 {
            return "\(Int(timeInterval / 60))分钟前"
        } else if timeInterval < 86400 {
            return "\(Int(timeInterval / 3600))小时前"
        } else {
            formatter.dateFormat = "MM-dd HH:mm"
            return formatter.string(from: item.timestamp)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    if let icon = item.appIcon {
                        Image(nsImage: icon)
                            .resizable()
                            .frame(width: 20, height: 20)
                            .cornerRadius(4)
                    } else {
                        Image(systemName: "app.fill")
                            .resizable()
                            .frame(width: 20, height: 20)
                            .foregroundColor(.gray)
                    }
                    Text(item.appName)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)

                    if let note = item.note, !note.isEmpty {
                        Text(note)
                            .font(.system(size: 10))
                            .foregroundColor(.accentColor)
                            .lineLimit(1)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(Color.accentColor.opacity(0.1))
                            )
                    }

                    Spacer()
                    Text(timeString)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                .frame(height: 28)
                .padding(.horizontal, 12)
                .padding(.top, 12)
                Divider()
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
            }
            .frame(height: 40)

            if case .image(let data) = item.content, let nsImage = NSImage(data: data) {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
            } else if case .text(let str) = item.content {
                Text(str)
                    .font(.system(size: 13))
                    .lineLimit(6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
            }
        }
        .frame(width: 260, height: 160)
        .background(
            Group {
                if isSelected {
                    Color(white: 0.91)
                } else if isHovering || isFocused {
                    Color(white: 0.96)
                } else {
                    Color(white: 0.99)
                }
            }
        )
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isFocused ? Color.accentColor : Color.clear, lineWidth: 2)
        )
        .shadow(
            color: isHovering ? Color.black.opacity(0.15) : Color.black.opacity(0.08),
            radius: isHovering ? 2 : 1,
            x: 0,
            y: isHovering ? 2 : 1
        )
        .scaleEffect(isSelected ? 0.95 : 1.0)
        .animation(.easeInOut(duration: 0.15), value: isSelected)
        .onHover { hovering in
            isHovering = hovering
        }
        .onDrag {
            NSItemProvider(object: item.id.uuidString as NSString)
        }
        .contextMenu {
            if let _ = onNote {
                Button("备注...") { onNote?() }
            }
        }
        .onTapGesture {
            isSelected = true
            onTap()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                isSelected = false
            }
        }
    }
}
