//
//  FloatingClipboardPanel.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import SwiftUI



struct FloatingClipboardPanel: View {
    @ObservedObject var viewModel: ClipboardViewModel   // 由 ViewModel 提供 items

    var body: some View {
        VStack(spacing: 0) {
            // 上方：工具栏（红色填充，后续补充功能）
            Rectangle()
                .fill(Color.red)
                .frame(height: toolBarHeight)   // 工具栏高度
            
            // 下方：横向滚动的列表（内容区域）
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(viewModel.items, id: \.self) { item in
                        ClipboardItemCard(item: item) {
                            viewModel.copyToClipboard(item)   // 使用 ViewModel 的方法
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)   // 水平方向占满整个窗口
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .frame(height: contentViewHeight)   // 内容区域高度
        }
        .frame(maxWidth: .infinity, maxHeight: panelHeight)   // 总高度 = toolBarHeight + contentViewHeight
        .background(BlurView())
        .cornerRadius(12)
        .shadow(radius: 4)
    }
}


struct ClipboardItemCard: View {
    let item: String
    let onTap: () -> Void
    @State private var isHovering = false
    @State private var isSelected = false

    var body: some View {
        Text(item)
            .padding()
            .frame(width: 160, height: 80)
            .background(
                Group {
                    if isSelected {
                        Color.green.opacity(0.3)  // 选中时的绿色反馈
                    } else if isHovering {
                        Color.blue.opacity(0.2)
                    } else {
                        Color.white.opacity(0.9)
                    }
                }
            )
            .cornerRadius(8)
            .shadow(radius: 2)
            .scaleEffect(isSelected ? 0.95 : 1.0)  // 点击时的缩放效果
            .animation(.easeInOut(duration: 0.15), value: isSelected)
            .onHover { hovering in
                isHovering = hovering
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

