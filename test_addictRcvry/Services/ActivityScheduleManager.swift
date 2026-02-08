import Foundation
import DeviceActivity
import FamilyControls
import ManagedSettings

// MARK: - Device Activity Name Extension
extension DeviceActivityName {
    static let daily = DeviceActivityName("daily_tracking")
}

// MARK: - Device Activity Event Name Extension
extension DeviceActivityEvent.Name {
    static let appUsageThreshold = DeviceActivityEvent.Name("app_usage_threshold")
}

// MARK: - Activity Schedule Manager
class ActivityScheduleManager: ObservableObject {
    static let shared = ActivityScheduleManager()
    
    @Published var isMonitoring: Bool = false
    @Published var monitoringStartTime: Date?
    @Published var errorMessage: String?
    
    private let deviceActivityCenter = DeviceActivityCenter()
    private let store = AppUsageStore.shared
    
    private init() {
        checkMonitoringStatus()
    }
    
    // MARK: - Monitoring Status
    
    func checkMonitoringStatus() {
        let activities = deviceActivityCenter.activities
        isMonitoring = activities.contains(.daily)
        
        if isMonitoring {
            monitoringStartTime = UserDefaults.standard.object(forKey: "monitoringStartTime") as? Date
        }
    }
    
    // MARK: - Start Monitoring
    
    func startMonitoring(selection: FamilyActivitySelection) {
        // Create daily schedule (midnight to midnight)
        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: 0, minute: 0, second: 0),
            intervalEnd: DateComponents(hour: 23, minute: 59, second: 59),
            repeats: true,
            warningTime: nil
        )
        
        // Create events for threshold tracking
        var events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]
        
        // Add threshold events for selected apps (e.g., notify every 30 minutes of usage)
        let thresholdEvent = DeviceActivityEvent(
            applications: selection.applicationTokens,
            categories: selection.categoryTokens,
            webDomains: selection.webDomainTokens,
            threshold: DateComponents(minute: 30)
        )
        events[.appUsageThreshold] = thresholdEvent
        
        do {
            try deviceActivityCenter.startMonitoring(
                .daily,
                during: schedule,
                events: events
            )
            
            isMonitoring = true
            monitoringStartTime = Date()
            UserDefaults.standard.set(monitoringStartTime, forKey: "monitoringStartTime")
            errorMessage = nil
            
            print("Started monitoring with schedule: \(schedule)")
        } catch {
            errorMessage = error.localizedDescription
            print("Failed to start monitoring: \(error)")
        }
    }
    
    // MARK: - Stop Monitoring
    
    func stopMonitoring() {
        deviceActivityCenter.stopMonitoring([.daily])
        isMonitoring = false
        monitoringStartTime = nil
        UserDefaults.standard.removeObject(forKey: "monitoringStartTime")
        print("Stopped monitoring")
    }
    
    // MARK: - Update Monitoring
    
    func updateMonitoring(selection: FamilyActivitySelection) {
        stopMonitoring()
        startMonitoring(selection: selection)
    }
    
    // MARK: - Get Current Activities
    
    var currentActivities: [DeviceActivityName] {
        deviceActivityCenter.activities
    }
    
    // MARK: - Monitoring Duration
    
    var monitoringDuration: String? {
        guard let startTime = monitoringStartTime else { return nil }
        
        let duration = Date().timeIntervalSince(startTime)
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}

// MARK: - Managed Settings Store
class AppShieldingManager {
    static let shared = AppShieldingManager()
    
    private let store = ManagedSettingsStore()
    
    private init() {}
    
    // Shield (block) selected applications
    func shieldApps(selection: FamilyActivitySelection) {
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty ? nil : ShieldSettings.ActivityCategoryPolicy.specific(selection.categoryTokens)
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
    }
    
    // Remove all shields
    func removeShields() {
        store.shield.applications = nil
        store.shield.applicationCategories = nil
        store.shield.webDomains = nil
    }
    
    // Clear all managed settings
    func clearAllSettings() {
        store.clearAllSettings()
    }
}
