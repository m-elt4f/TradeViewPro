import SwiftUI
import BackgroundTasks

@main
struct ApexTradeApp: App {
    @State private var environment = AppEnvironment()
    static let alertRefreshIdentifier = "com.apextrade.personal.alertRefresh"

    init() {
        registerBackgroundTasks()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(environment)
                .preferredColorScheme(environment.resolvedColorScheme)
                .task {
                    _ = await AlertEngine.requestNotificationPermission()
                    Self.scheduleAlertRefresh()
                }
        }
    }

    private func registerBackgroundTasks() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.alertRefreshIdentifier, using: nil) { task in
            Self.scheduleAlertRefresh()
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            let work = Task {
                await environment.refreshWatchlistQuotes()
                refreshTask.setTaskCompleted(success: true)
            }
            refreshTask.expirationHandler = {
                work.cancel()
                refreshTask.setTaskCompleted(success: false)
            }
        }
    }

    static func scheduleAlertRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: alertRefreshIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}
