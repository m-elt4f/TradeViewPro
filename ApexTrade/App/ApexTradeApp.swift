import SwiftUI
import BackgroundTasks

@main
struct ApexTradeApp: App {
    @State private var environment: AppEnvironment
    static let alertRefreshIdentifier = "com.apextrade.personal.alertRefresh"

    init() {
        let model = AppEnvironment()
        _environment = State(initialValue:model)
        Self.registerBackgroundTasks(model)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(environment)
                .preferredColorScheme(environment.resolvedColorScheme)
                .task {
                    Self.scheduleAlertRefresh()
                }
        }
    }

    private static func registerBackgroundTasks(_ environment: AppEnvironment) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.alertRefreshIdentifier, using: nil) { task in
            Self.scheduleAlertRefresh()
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            let work = Task {
                await environment.refreshWatchlistQuotes()
                refreshTask.setTaskCompleted(success: !Task.isCancelled)
            }
            refreshTask.expirationHandler = {
                work.cancel()
            }
        }
    }

    static func scheduleAlertRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: alertRefreshIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}
