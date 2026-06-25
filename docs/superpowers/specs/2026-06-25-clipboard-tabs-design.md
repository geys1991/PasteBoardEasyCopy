# 剪贴板 Tab 分类功能设计

## 概述

在浮动面板工具栏中增加 tab 分类功能，支持默认区和自定义区，用户可将条目从默认区拖动到自定义区保存常用内容。

## 数据模型

### ClipboardItem（修改）

新增 `tabId` 字段标识归属：

```swift
struct ClipboardItem: Identifiable, Equatable {
    let id: UUID
    let text: String
    let timestamp: Date
    let appName: String
    let appBundleIdentifier: String?
    var tabId: String  // "default" | custom-tab-uuid
}
```

所有条目存在同一个扁平数组中，通过 `tabId` 区分归属。移动条目只需修改 `tabId`。

### TabConfig（新增）

```swift
struct TabConfig: Identifiable, Codable {
    let id: String       // UUID string
    var name: String     // 用户命名的 tab 名称
}
```

### 存储

Tab 配置存入 UserDefaults（数量少，结构简单）。条目暂不持久化（后续独立处理）。

## 工具栏布局

```
┌──────────────────────────────────────────────────────┐
│ [默认] [个人信息] [工作账号] [+]  ← 横向滚动     │ 12条 │
└──────────────────────────────────────────────────────┘
```

- **左侧**：横向滚动的 tab 标签栏
  - ScrollView(.horizontal) + HStack of tab chips
  - 当前选中的 tab 高亮（填充色），其余为 outlined ghost 样式
  - `+` 按钮始终在末尾（放在 ScrollView 之外的固定位置），点击弹出 NSAlert 输入框新建 tab
  - 右键 tab 标签弹出 ContextMenu：重命名、删除（默认 tab 不可删除/重命名）
- **右侧**：固定信息区，不随左侧滚动，当前仅显示条目数

## 交互

### Tab 切换

点击 tab 标签切换当前选中 tab，内容区过滤显示对应条目。

### 拖拽移动（核心交互）

- 使用 SwiftUI `onDrag` / `onDrop` API
- 内容区卡片 `onDrag` 传递 item 的唯一标识
- tab 标签区域 `onDrop` 接收拖拽，修改目标条目的 `tabId`
- 拖到 `+` 按钮上：弹出新建 tab 输入框 → 确认后条目移动到新 tab
- 不支持跨应用拖拽（只接受 `ClipboardItem` 标识类型）

### 点击复制

所有 tab 下点击卡片的行为一致：复制到剪贴板 → 面板自动隐藏。

### Tab 管理

- 新建：点击 `+` 按钮或拖拽条目到 `+` 上时弹出输入框
- 重命名：右键 tab 标签，弹出输入框修改
- 删除：右键 tab 标签确认删除，该 tab 下的条目也一并删除

## 修改范围

### 新增文件
- `Clipboard/ClipboardTabManager.swift` — Tab 配置管理 + UserDefaults 持久化

### 修改文件
- `Clipboard/ClipboardItem.swift` — 新增 `tabId` 字段
- `Clipboard/ClipboardManager.swift` — 接入 TabManager，支持移动条目
- `Clipboard/ClipboardViewModel.swift` — 新增 selectedTabId、tabs、过滤后的 items
- `Panel/FloatingClipboardPanel.swift` — 重构工具栏、增加拖拽支持、ContextMenu
- `Panel/FloatingPanelController.swift` — 面板总高度可能需要微调（tab 标签栏增加高度）

## 暂不处理

- 条目跨会话持久化（SQLite）
- 键盘导航切换 tab
- 搜索/过滤功能
- Tab 排序拖拽

## 风险点

- SwiftUI `onDrag` / `onDrop` 在 macOS 上 API 支持有限，拖拽到 `+` 按钮弹出新建面板的逻辑可能需要回退为手动操作（拖到 tab 上移动 + 右键菜单"移动到新 tab"）。如果拖拽到 `+` 新建实现困难，先用右键菜单替代。
