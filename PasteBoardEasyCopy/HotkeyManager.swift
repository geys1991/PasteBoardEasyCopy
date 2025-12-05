//
//  HotkeyManager.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import Foundation
import HotKey

class HotkeyManager {
  static let shared = HotkeyManager()
  
  private var toggleHotkey: HotKey?
  
  var onTogglePanel: (() -> Void)?
  
  func setupHotkey() {
    toggleHotkey = HotKey(key: .v, modifiers: [.command, .option])
    toggleHotkey?.keyDownHandler = { [weak self] in
      self?.onTogglePanel?()
    }
  }
}
