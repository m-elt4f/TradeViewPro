import SwiftUI
import BackgroundTasks

@main
struct ApexTradeApp: App {
    static let alertRefreshIdentifier = "com.apextrade.personal.alertRefresh"
    @State private var access = AccessModel()
    @Environment(\.scenePhase) private var phase

    init() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier:Self.alertRefreshIdentifier,using:nil) { task in
            let job = Task { @MainActor in
                do {
                    guard let token = SessionVault.read() else { throw AccessError.denied }
                    _ = try await AccessAPI.send("validate",value:token)
                    try Task.checkCancellation()
                    Self.scheduleAlertRefresh()
                    let model = AppEnvironment(automatic:false)
                    await model.bootstrap()
                    await model.refreshMonitored()
                    task.setTaskCompleted(success:!Task.isCancelled)
                } catch { task.setTaskCompleted(success:false) }
            }
            task.expirationHandler = { job.cancel() }
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if access.page == .welcome {
                    Welcome { access.proceed() }
                } else if let model = access.model {
                    ContentView()
                        .environment(model)
                        .task { await access.enforceExpiry() }
                        .preferredColorScheme(model.resolvedColorScheme)
                        .task(id:phase) {
                            guard phase == .active else { return }
                            Self.scheduleAlertRefresh()
                            async let feeds: Void = model.runMarketFeeds()
                            while !Task.isCancelled {
                                await model.refreshMonitored()
                                try? await Task.sleep(for:.seconds(60))
                            }
                            _ = await feeds
                        }
                } else if access.page == .checking { SessionCheckView(access:access) }
                else { InviteView(access:access) }
            }
            .overlay { if phase == .background { Color.black.ignoresSafeArea() } }
            .onChange(of:phase) { if phase == .background { access.suspend() } else if phase == .active { access.resume() } }
            .task(id:phase) {
                guard phase == .active else { return }
                await access.monitor()
            }
        }
    }

    static func scheduleAlertRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: alertRefreshIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}
