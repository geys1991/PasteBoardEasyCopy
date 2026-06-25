import Foundation

struct TabConfig: Identifiable, Codable, Equatable {
    let id: String
    var name: String
}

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
