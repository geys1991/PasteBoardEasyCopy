//
//  ClipboardStore.swift
//  PasteBoardEasyCopy
//
//  Created by 密码0000 on 2025/12/3.
//

import Foundation
import SQLite

class ClipboardStore {

    private var db: Connection?

    // Table
    private let table = Table("clipboard_items")

    // Columns
    private let colId = Expression<String>("id")
    private let colContentType = Expression<String>("content_type")
    private let colTextValue = Expression<String?>("text_value")
    private let colImageBlob = Expression<Data?>("image_blob")
    private let colTimestamp = Expression<Double>("timestamp")
    private let colAppName = Expression<String>("app_name")
    private let colAppBundleId = Expression<String?>("app_bundle_id")
    private let colTabId = Expression<String>("tab_id")
    private let colNote = Expression<String?>("note")

    init() {
        setupDatabase()
    }

    private func setupDatabase() {
        let paths = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        let appSupportDir = paths[0].appendingPathComponent("PasteBoardEasyCopy")

        try? FileManager.default.createDirectory(at: appSupportDir, withIntermediateDirectories: true)

        let dbPath = appSupportDir.appendingPathComponent("clipboard.db").path

        do {
            db = try Connection(dbPath)
            try createTableIfNeeded()
        } catch {
            print("Failed to open database: \(error)")
        }
    }

    private func createTableIfNeeded() throws {
        guard let db = db else { return }
        try db.run(table.create(ifNotExists: true) { t in
            t.column(colId, primaryKey: true)
            t.column(colContentType)
            t.column(colTextValue)
            t.column(colImageBlob)
            t.column(colTimestamp)
            t.column(colAppName)
            t.column(colAppBundleId)
            t.column(colTabId)
            t.column(colNote)
        })
        // Migration: add note column if upgrading from v1 schema
        try? db.run(table.addColumn(colNote, defaultValue: nil))
    }

    func loadAll() -> [ClipboardItem] {
        guard let db = db else { return [] }
        do {
            let rows = try db.prepare(table.order(colTimestamp.desc))
            return rows.compactMap { rowToItem($0) }
        } catch {
            print("Failed to load items: \(error)")
            return []
        }
    }

    func insert(_ item: ClipboardItem) {
        guard let db = db else { return }
        do {
            let (contentType, textValue, imageBlob) = contentToColumns(item.content)
            try db.run(table.insert(
                colId <- item.id.uuidString,
                colContentType <- contentType,
                colTextValue <- textValue,
                colImageBlob <- imageBlob,
                colTimestamp <- item.timestamp.timeIntervalSince1970,
                colAppName <- item.appName,
                colAppBundleId <- item.appBundleIdentifier,
                colTabId <- item.tabId,
                colNote <- item.note
            ))
        } catch {
            print("Failed to insert item: \(error)")
        }
    }

    func update(_ item: ClipboardItem) {
        guard let db = db else { return }
        let row = table.filter(colId == item.id.uuidString)
        let (contentType, textValue, imageBlob) = contentToColumns(item.content)
        do {
            try db.run(row.update(
                colContentType <- contentType,
                colTextValue <- textValue,
                colImageBlob <- imageBlob,
                colTimestamp <- item.timestamp.timeIntervalSince1970,
                colAppName <- item.appName,
                colAppBundleId <- item.appBundleIdentifier,
                colTabId <- item.tabId,
                colNote <- item.note
            ))
        } catch {
            print("Failed to update item: \(error)")
        }
    }

    func delete(id: UUID) {
        guard let db = db else { return }
        let row = table.filter(colId == id.uuidString)
        do {
            try db.run(row.delete())
        } catch {
            print("Failed to delete item: \(error)")
        }
    }

    func clearAll() {
        guard let db = db else { return }
        do {
            try db.run(table.delete())
        } catch {
            print("Failed to clear: \(error)")
        }
    }

    // MARK: - Private helpers

    private func rowToItem(_ row: Row) -> ClipboardItem? {
        guard let id = UUID(uuidString: row[colId]),
              let timestamp = Date(timeIntervalSince1970: row[colTimestamp]) as Date? else {
            return nil
        }

        let content: ClipboardContent
        switch row[colContentType] {
        case "image":
            if let data = row[colImageBlob] {
                content = .image(data)
            } else {
                return nil
            }
        default:
            content = .text(row[colTextValue] ?? "")
        }

        return ClipboardItem(
            id: id,
            content: content,
            timestamp: timestamp,
            appName: row[colAppName],
            appBundleIdentifier: row[colAppBundleId],
            tabId: row[colTabId],
            note: row[colNote]
        )
    }

    private func contentToColumns(_ content: ClipboardContent) -> (contentType: String, textValue: String?, imageBlob: Data?) {
        switch content {
        case .text(let str):
            return ("text", str, nil)
        case .image(let data):
            return ("image", nil, data)
        }
    }
}
