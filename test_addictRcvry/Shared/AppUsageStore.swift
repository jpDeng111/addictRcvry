import Foundation

// MARK: - App Usage Store
/// Manages persistent storage of app usage data via App Groups
/// Shared between main app and DeviceActivityMonitor extension
class AppUsageStore {
    static let shared = AppUsageStore()
    
    private let appGroupIdentifier = "group.com.jipengdeng.addictRcvry"
    private let dailySummariesKey = "dailyUsageSummaries"
    private let monitoredAppsKey = "monitoredApps"
    private let lastSyncKey = "lastSyncDate"
    
    private var userDefaults: UserDefaults? {
        UserDefaults(suiteName: appGroupIdentifier)
    }
    
    private init() {}
    
    // MARK: - Date Helpers
    
    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }
    
    private var todayKey: String {
        dateFormatter.string(from: Date())
    }
    
    // MARK: - Daily Summaries
    
    func getAllDailySummaries() -> [DailyUsageSummary] {
        guard let data = userDefaults?.data(forKey: dailySummariesKey),
              let summaries = try? JSONDecoder().decode([DailyUsageSummary].self, from: data) else {
            return []
        }
        return summaries.sorted { $0.date > $1.date }
    }
    
    func getDailySummary(for date: String) -> DailyUsageSummary? {
        getAllDailySummaries().first { $0.date == date }
    }
    
    func getTodaySummary() -> DailyUsageSummary {
        if let existing = getDailySummary(for: todayKey) {
            return existing
        }
        return DailyUsageSummary(date: todayKey)
    }
    
    func saveDailySummary(_ summary: DailyUsageSummary) {
        var summaries = getAllDailySummaries()
        
        if let index = summaries.firstIndex(where: { $0.date == summary.date }) {
            summaries[index] = summary
        } else {
            summaries.append(summary)
        }
        
        // Keep only last 30 days
        let sortedSummaries = summaries.sorted { $0.date > $1.date }
        let trimmedSummaries = Array(sortedSummaries.prefix(30))
        
        if let data = try? JSONEncoder().encode(trimmedSummaries) {
            userDefaults?.set(data, forKey: dailySummariesKey)
        }
    }
    
    // MARK: - App Usage Recording
    
    func recordAppUsage(bundleId: String, appName: String, category: String, startTime: Date, endTime: Date) {
        let date = dateFormatter.string(from: startTime)
        var summary = getDailySummary(for: date) ?? DailyUsageSummary(date: date)
        
        let session = UsageSession(startTime: startTime, endTime: endTime)
        
        if let index = summary.appRecords.firstIndex(where: { $0.bundleId == bundleId }) {
            summary.appRecords[index].addSession(session)
        } else {
            var newRecord = AppUsageRecord(
                bundleId: bundleId,
                appName: appName,
                category: category,
                date: date
            )
            newRecord.addSession(session)
            summary.appRecords.append(newRecord)
        }
        
        summary.updateTotals()
        summary.isSynced = false
        saveDailySummary(summary)
    }
    
    func addUsageTime(bundleId: String, appName: String, category: String, seconds: Int) {
        let now = Date()
        let startTime = now.addingTimeInterval(-Double(seconds))
        recordAppUsage(bundleId: bundleId, appName: appName, category: category, startTime: startTime, endTime: now)
    }
    
    // MARK: - Today's Usage
    
    func getTodayTotalSeconds() -> Int {
        getTodaySummary().totalSeconds
    }
    
    func getTodayAppUsage() -> [AppUsageRecord] {
        getTodaySummary().appRecords.sorted { $0.totalSeconds > $1.totalSeconds }
    }
    
    // MARK: - Weekly Stats
    
    func getWeeklyStats() -> (totalSeconds: Int, dailyAverage: Int, days: [DailyUsageSummary]) {
        let calendar = Calendar.current
        let today = Date()
        let weekAgo = calendar.date(byAdding: .day, value: -7, to: today)!
        
        let summaries = getAllDailySummaries().filter { summary in
            if let date = dateFormatter.date(from: summary.date) {
                return date >= weekAgo && date <= today
            }
            return false
        }
        
        let total = summaries.reduce(0) { $0 + $1.totalSeconds }
        let average = summaries.isEmpty ? 0 : total / summaries.count
        
        return (total, average, summaries)
    }
    
    // MARK: - Monitored Apps
    
    func getMonitoredApps() -> [MonitoredAppInfo] {
        guard let data = userDefaults?.data(forKey: monitoredAppsKey),
              let apps = try? JSONDecoder().decode([MonitoredAppInfo].self, from: data) else {
            return []
        }
        return apps
    }
    
    func saveMonitoredApps(_ apps: [MonitoredAppInfo]) {
        if let data = try? JSONEncoder().encode(apps) {
            userDefaults?.set(data, forKey: monitoredAppsKey)
        }
    }
    
    func addMonitoredApp(_ app: MonitoredAppInfo) {
        var apps = getMonitoredApps()
        if !apps.contains(where: { $0.bundleId == app.bundleId }) {
            apps.append(app)
            saveMonitoredApps(apps)
        }
    }
    
    func removeMonitoredApp(bundleId: String) {
        var apps = getMonitoredApps()
        apps.removeAll { $0.bundleId == bundleId }
        saveMonitoredApps(apps)
    }
    
    // MARK: - Sync Status
    
    func getUnsyncedSummaries() -> [DailyUsageSummary] {
        getAllDailySummaries().filter { !$0.isSynced }
    }
    
    func markSummaryAsSynced(date: String) {
        var summaries = getAllDailySummaries()
        if let index = summaries.firstIndex(where: { $0.date == date }) {
            summaries[index].isSynced = true
            if let data = try? JSONEncoder().encode(summaries) {
                userDefaults?.set(data, forKey: dailySummariesKey)
            }
        }
    }
    
    func getLastSyncDate() -> Date? {
        userDefaults?.object(forKey: lastSyncKey) as? Date
    }
    
    func updateLastSyncDate() {
        userDefaults?.set(Date(), forKey: lastSyncKey)
    }
    
    // MARK: - Clear Data
    
    func clearAllData() {
        userDefaults?.removeObject(forKey: dailySummariesKey)
        userDefaults?.removeObject(forKey: monitoredAppsKey)
        userDefaults?.removeObject(forKey: lastSyncKey)
    }
    
    func clearTodayData() {
        var summaries = getAllDailySummaries()
        summaries.removeAll { $0.date == todayKey }
        if let data = try? JSONEncoder().encode(summaries) {
            userDefaults?.set(data, forKey: dailySummariesKey)
        }
    }
}
