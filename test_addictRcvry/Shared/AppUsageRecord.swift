import Foundation

// MARK: - Usage Session
struct UsageSession: Codable, Identifiable {
    let id: String
    let startTime: Date
    let endTime: Date
    let durationSeconds: Int
    
    init(startTime: Date, endTime: Date) {
        self.id = UUID().uuidString
        self.startTime = startTime
        self.endTime = endTime
        self.durationSeconds = Int(endTime.timeIntervalSince(startTime))
    }
}

// MARK: - App Usage Record
struct AppUsageRecord: Codable, Identifiable {
    let id: String
    let bundleId: String
    let appName: String
    let category: String
    let date: String // Format: yyyy-MM-dd
    var totalSeconds: Int
    var sessions: [UsageSession]
    let createdAt: Date
    var updatedAt: Date
    var isSynced: Bool
    
    init(bundleId: String, appName: String, category: String, date: String) {
        self.id = UUID().uuidString
        self.bundleId = bundleId
        self.appName = appName
        self.category = category
        self.date = date
        self.totalSeconds = 0
        self.sessions = []
        self.createdAt = Date()
        self.updatedAt = Date()
        self.isSynced = false
    }
    
    mutating func addSession(_ session: UsageSession) {
        sessions.append(session)
        totalSeconds += session.durationSeconds
        updatedAt = Date()
        isSynced = false
    }
    
    var formattedDuration: String {
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        
        if hours > 0 {
            return String(format: "%dh %dm", hours, minutes)
        } else {
            return String(format: "%dm", max(1, minutes))
        }
    }
}

// MARK: - Daily Usage Summary
struct DailyUsageSummary: Codable, Identifiable {
    let id: String
    let date: String
    var totalSeconds: Int
    var appRecords: [AppUsageRecord]
    var isSynced: Bool
    
    init(date: String) {
        self.id = UUID().uuidString
        self.date = date
        self.totalSeconds = 0
        self.appRecords = []
        self.isSynced = false
    }
    
    mutating func updateTotals() {
        totalSeconds = appRecords.reduce(0) { $0 + $1.totalSeconds }
    }
    
    var formattedTotalDuration: String {
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        
        if hours > 0 {
            return String(format: "%dh %dm", hours, minutes)
        } else {
            return String(format: "%dm", max(1, minutes))
        }
    }
    
    var topApps: [AppUsageRecord] {
        appRecords.sorted { $0.totalSeconds > $1.totalSeconds }
    }
}

// MARK: - App Info (for monitored apps)
struct MonitoredAppInfo: Codable, Identifiable, Hashable {
    let id: String
    let bundleId: String
    let displayName: String
    let category: String
    
    init(bundleId: String, displayName: String, category: String = "Other") {
        self.id = bundleId
        self.bundleId = bundleId
        self.displayName = displayName
        self.category = category
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(bundleId)
    }
    
    static func == (lhs: MonitoredAppInfo, rhs: MonitoredAppInfo) -> Bool {
        lhs.bundleId == rhs.bundleId
    }
}
