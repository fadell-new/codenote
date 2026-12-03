import SwiftUI
import SwiftData

@main
@MainActor
struct CodenoteApp: App {
    private let container: ModelContainer
    @StateObject private var app: AppModel

    init() {
        let (container, error) = Persistence.makeContainer()
        self.container = container
        _app = StateObject(wrappedValue: AppModel(container: container, startupError: error))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
        }
        .modelContainer(container)
        .commands {
            CodenoteCommands()
        }
    }
}

enum Persistence {
    static func makeContainer() -> (ModelContainer, Error?) {
        do {
            let container = try ModelContainer(for: Note.self, Page.self, Folder.self)
            return (container, nil)
        } catch {
            let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
            let fallback = try! ModelContainer(
                for: Note.self,
                Page.self,
                Folder.self,
                configurations: configuration
            )
            return (fallback, error)
        }
    }
}
