# 剪贴板 Tab 分类功能实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在浮动面板工具栏实现 tab 分类功能，支持默认区自动记录 + 自定义区手动保存常用内容，条目可通过拖拽在 tab 间移动。

**Architecture:** 所有条目存在单一扁平数组 `[ClipboardItem]` 中，通过 `tabId` 字段区分归属。Tab 配置由 `ClipboardTabManager` 独立管理并持久化到 UserDefaults。ViewModel 提供过滤后的数据给 View 层渲染。

**Tech Stack:** Swift, SwiftUI, AppKit (NSAlert), Combine, UserDefaults

## Global Constraints

- SwiftUI `onDrag`/`onDrop` 在 macOS 上支持有限，拖拽到 `+` 新建 tab 若实现困难，回退为右键菜单
- 默认 tab (id="default") 不可删除、不可重命名
- 所有 tab 下点击卡片行为一致：复制到剪贴板 → 面板自动隐藏
- 暂不实现条目持久化

---

### Task 1: 给 ClipboardItem 添加 tabId 字段

**Files:**
- Modify: `PasteBoardEasyCopy/Clipboard/ClipboardItem.swift`

**Produces:** `ClipboardItem` 新增 `var tabId: String`，默认值为 `"default"`

- [ ] **Step 1: 添加 tabId 字段和更新 init**

在 `ClipboardItem` 中添加 `tabId` 属性并更新 `init` 签名：

```swift
struct ClipboardItem: Identifiable, Equatable {
    let id: UUID
    let text: String
    let timestamp: Date
    let appName: String
    let appBundleIdentifier: String?
    var tabId: String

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
```

- [ ] **Step 2: 验证编译通过**

在 Xcode 中 Build (`Cmd+B`)，确认无编译错误。

---

### Task 2: 新建 ClipboardTabManager

**Files:**
- Create: `PasteBoardEasyCopy/Clipboard/ClipboardTabManager.swift`

**Produces:** `ClipboardTabManager` 类，提供 tab 的 CRUD 操作和 UserDefaults 持久化

- [ ] **Step 1: 定义 TabConfig 模型**

```swift
struct TabConfig: Identifiable, Codable, Equatable {
    let id: String
    var name: String
}
```

- [ ] **Step 2: 补全 ClipboardTabManager 类及 UserDefaults 持久化**

```swift
import Foundation

class ClipboardTabManager: ObservableObject {
    @Published var tabs: [TabConfig] = []

    private let defaultsKey = "clipboard_tabs_v1"

    init() {
        load()
        if tabs.isEmpty {
            tabs = [TabConfig(id: "default", name: "默认")]
            save()
        }
    }

    func addTab(name: String) -> TabConfig {
        let tab = TabConfig(id: UUID().uuidString, name: name)
        tabs.append(tab)
        save()
        return tab
    }

    func renameTab(id: String, name: String) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs[index].name = name
        save()
    }

    func deleteTab(id: String) {
        guard id != "default" else { return }
        tabs.removeAll { $0.id == id }
        save()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode([TabConfig].self, from: data)
        else { return }
        tabs = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(tabs) else { return }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }
}
```

- [ ] **Step 3: 验证编译通过**

Build (`Cmd+B`)，确认无编译错误。

---

### Task 3: 更新 ClipboardManager

**Files:**
- Modify: `PasteBoardEasyCopy/Clipboard/ClipboardManager.swift`

**Consumes:** ClipboardItem.tabId (Task 1)

**Produces:** `ClipboardManager` 在 `handlePasteboardChange` 中设置 `tabId = "default"`；新增 `moveItem(id:toTab:)`

- [ ] **Step 1: 新增 moveItem 方法**

在 `ClipboardManager` 类中添加：

```swift
func moveItem(id: UUID, toTab tabId: String) {
    guard let index = items.firstIndex(where: { $0.id == id }) else { return }
    items[index].tabId = tabId
}
```

位置放在 `insertNewItem` 方法之后。

- [ ] **Step 2: 验证编译通过**

Build (`Cmd+B`)。

---

### Task 4: 更新 ClipboardViewModel

**Files:**
- Modify: `PasteBoardEasyCopy/Clipboard/ClipboardViewModel.swift`

**Consumes:**
- `ClipboardTabManager` (Task 2)
- `ClipboardManager.moveItem(id:toTab:)` (Task 3)

**Produces:**
- `@Published var selectedTabId: String`
- `@Published var tabs: [TabConfig]`
- tab 操作方法
- 删除 tab 时将其条目移回 default

- [ ] **Step 1: 完整重写 ClipboardViewModel**

```swift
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
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(item.text, forType: .string)
        clipboardManager.updateChangeCount()
        onItemCopied?()
    }

    func moveItem(id: UUID, toTab tabId: String) {
        clipboardManager.moveItem(id: id, toTab: tabId)
    }

    func removeItem(at index: Int) {
        clipboardManager.items.remove(at: index)
    }

    func clearAll() {
        clipboardManager.items.removeAll()
    }
}
```

- [ ] **Step 2: 验证编译通过**

Build (`Cmd+B`)。

---

### Task 5: 重建 FloatingClipboardPanel 工具栏

**Files:**
- Modify: `PasteBoardEasyCopy/Panel/FloatingClipboardPanel.swift`

**Consumes:**
- `ClipboardViewModel.selectedTabId`, `tabs`, `currentTabItemCount` (Task 4)

**Produces:** 实际可用的工具栏 UI（tab 标签栏 + 信息区）

- [ ] **Step 1: 添加常量定义**

在文件顶部 `FloatingClipboardPanel` 之前添加新常量：

```swift
let tabBarHeight: CGFloat = 40      // tab 标签栏高度
let infoAreaWidth: CGFloat = 60     // 右侧信息区宽度
let tabChipHeight: CGFloat = 28     // 单个 tab 标签高度
```

- [ ] **Step 2: 更新 contentViewHeight 配置**

修改文件末尾 `FloatingPanelController.swift` 中的常量（后面会单独处理），但先更新 `FloatingClipboardPanel` 中使用的值。实际上这些常量在 `FloatingPanelController.swift` 中定义，这里先不管，先写 UI。

- [ ] **Step 3: 替换工具栏区域**

将 `FloatingClipboardPanel` 的 body 中的红色 Rectangle 替换为实际工具栏：

```swift
struct FloatingClipboardPanel: View {
    @ObservedObject var viewModel: ClipboardViewModel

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
                                onTap: { viewModel.selectedTabId = tab.id }
                            )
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
}

struct TabChip: View {
    let name: String
    let isSelected: Bool
    let onTap: () -> Void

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
    }
}
```

- [ ] **Step 4: 验证编译通过**

Build (`Cmd+B`)。

---

### Task 6: 添加拖拽支持与 ContextMenu

**Files:**
- Modify: `PasteBoardEasyCopy/Panel/FloatingClipboardPanel.swift`

**Consumes:** Tab toolbar UI (Task 5), ViewModel APIs (Task 4)

**Produces:** 拖拽移动条目、右键菜单管理 tab、`+` 新建按钮

- [ ] **Step 1: 给 TabChip 添加 onDrop**

在 `TabChip` 的 body 末尾（`.onTapGesture` 之后）添加：

```swift
.onDrop(of: ["public.utf8-plain-text"], isTargeted: nil) { providers in
    handleDrop(providers: providers)
}
```

在 `TabChip` 中添加属性和方法：

```swift
var onDropItem: ((UUID) -> Void)?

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
```

- [ ] **Step 2: 给 ClipboardItemCard 添加 onDrag**

在 `ClipboardItemCard` 的 body 中 `.onTapGesture` 之前添加：

```swift
.onDrag {
    NSItemProvider(object: item.id.uuidString as NSString)
}
```

- [ ] **Step 3: 在 ForEach 中连接 TabChip 的 onDrop**

更新 `FloatingClipboardPanel` 中的 ForEach：

```swift
ForEach(viewModel.tabs) { tab in
    TabChip(
        name: tab.name,
        isSelected: tab.id == viewModel.selectedTabId,
        onTap: { viewModel.selectedTabId = tab.id },
        onDropItem: { itemId in
            viewModel.moveItem(id: itemId, toTab: tab.id)
        }
    )
}
```

- [ ] **Step 4: 添加 Tab 右键 ContextMenu（重命名/删除）**

在 `TabChip` 的 body 中 `.onTapGesture` 之后添加：

```swift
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
```

在 `TabChip` 中添加属性：

```swift
var isDefault: Bool = false
var renameAction: (() -> Void)?
var deleteAction: (() -> Void)?
```

更新 ForEach 中的 TabChip 调用：

```swift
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
```

- [ ] **Step 5: 添加 + 新建按钮**

在 `FloatingClipboardPanel` 的工具栏 ScrollView 关闭括号之后、右侧信息区之前，添加 `+` 按钮。完整的工具栏 HStack 现在为：

```swift
HStack(spacing: 0) {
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

    // 右侧固定信息区
    HStack(spacing: 8) {
        Text("\(viewModel.currentTabItemCount)条")
            .font(.system(size: 11))
            .foregroundColor(.secondary)
    }
    .padding(.horizontal, 12)
}
```

- [ ] **Step 6: 添加 NSAlert 弹窗辅助方法**

在 `FloatingClipboardPanel` 中添加两个 `@State` 属性和弹窗方法。但 NSAlert 在 SwiftUI View 中无法直接使用 `.alert` 修改器（因为需要文本输入）。改为在 `FloatingPanelController` 中处理或在 View 中使用 `NSAlert` 的 `beginSheetModal`：

在 `FloatingClipboardPanel` 中添加方法：

```swift
private func showNewTabAlert() {
    let alert = NSAlert()
    alert.messageText = "新建分类"
    alert.informativeText = "输入分类名称："
    let textField = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
    textField.placeholderString = "分类名称"
    alert.accessoryView = textField
    alert.addButton(withTitle: "确定")
    alert.addButton(withTitle: "取消")
    if alert.runModal() == .alertFirstButtonReturn {
        let name = textField.stringValue.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty {
            viewModel.addTab(name: name)
        }
    }
}

private func showRenameAlert(tabId: String, currentName: String) {
    let alert = NSAlert()
    alert.messageText = "重命名分类"
    let textField = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
    textField.stringValue = currentName
    alert.accessoryView = textField
    alert.addButton(withTitle: "确定")
    alert.addButton(withTitle: "取消")
    if alert.runModal() == .alertFirstButtonReturn {
        let name = textField.stringValue.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty {
            viewModel.renameTab(id: tabId, name: name)
        }
    }
}
```

- [ ] **Step 7: 添加拖拽到 + 按钮创建新 Tab 的处理**

在 `FloatingClipboardPanel` 中添加：

```swift
@State private var pendingDropItemId: UUID? = nil

private func handleNewTabDrop(providers: [NSItemProvider]) {
    for provider in providers {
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
}

private func showNewTabAlertWithItem() {
    let alert = NSAlert()
    alert.messageText = "新建分类"
    alert.informativeText = "输入分类名称："
    let textField = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
    textField.placeholderString = "分类名称"
    alert.accessoryView = textField
    alert.addButton(withTitle: "确定")
    alert.addButton(withTitle: "取消")
    if alert.runModal() == .alertFirstButtonReturn {
        let name = textField.stringValue.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty {
            viewModel.addTab(name: name)
            if let itemId = pendingDropItemId {
                viewModel.moveItem(id: itemId, toTab: viewModel.selectedTabId)
            }
        }
    }
    pendingDropItemId = nil
}
```

- [ ] **Step 8: 验证编译通过**

Build (`Cmd+B`)。

---

### Task 7: 更新面板高度配置

**Files:**
- Modify: `PasteBoardEasyCopy/Panel/FloatingPanelController.swift`

**Consumes:** 工具栏重构 (Task 5)

- [ ] **Step 1: 更新面板高度常量**

工具栏从 60px 无功能占位变为 40px tab 标签栏，更新常量：

```swift
let toolBarHeight: CGFloat = 40
let contentViewHeight: CGFloat = 200
let panelHeight: CGFloat = toolBarHeight + contentViewHeight
```

- [ ] **Step 2: 验证编译通过**

Build (`Cmd+B`)。
