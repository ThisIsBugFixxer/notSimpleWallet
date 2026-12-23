import SwiftUI
import SwiftData

@main
struct MyApp: App {

    // Created once and kept for the lifetime of the app.
    private let dependencies: AppDependencies

    // Initialise the database and managers when the app starts.
    init() {
        do {
            self.dependencies = try AppDependencies()
        } catch {
            fatalError("Database initialisation failed: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .environment(dependencies)
        }
        .modelContainer(dependencies.modelContainer)
    }
}
