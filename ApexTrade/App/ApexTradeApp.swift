import SwiftUI
import BackgroundTasks

@main
struct ApexTradeApp: App {
    @State private var environment: AppEnvironment
    @Environment(\.scenePhase) private var phase
    static let alertRefreshIdentifier = "com.apextrade.personal.alertRefresh"

    init() {
        if ProcessInfo.processInfo.arguments.contains("-testIntro") { UserDefaults.standard.removeObject(forKey:"intro.build4") }
        let model = AppEnvironment()
        _environment = State(initialValue:model)
        Self.registerBackgroundTasks(model)
    }

    @AppStorage("intro.build4") private var seen = false
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(environment)
                .accessibilityHidden(!seen)
                .overlay {
                    if !seen {
                        Welcome { withAnimation(.easeOut(duration:0.25)) { seen = true } }
                    }
                }
                .preferredColorScheme(environment.resolvedColorScheme)
                .task(id:phase) {
                    guard phase == .active else { return }
                    Self.scheduleAlertRefresh()
                    async let feeds: Void = environment.runMarketFeeds()
                    while !Task.isCancelled {
                        await environment.refreshMonitored()
                        try? await Task.sleep(for:.seconds(60))
                    }
                    _ = await feeds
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
                await environment.refreshMonitored()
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
