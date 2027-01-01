import OSLog

enum AppLogger {
    private static let subsystem = "com.apextrade.personal"
    static let network = Logger(subsystem: subsystem, category: "network")
    static let chart = Logger(subsystem: subsystem, category: "chart")
    static let alerts = Logger(subsystem: subsystem, category: "alerts")
    static let trading = Logger(subsystem: subsystem, category: "trading")
}
