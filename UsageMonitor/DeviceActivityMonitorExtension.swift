import DeviceActivity
import ManagedSettings
import FamilyControls
import Foundation

// MARK: - Device Activity Monitor Extension
/// This extension monitors device activity and records app usage
/// It runs in a separate process and shares data via App Groups
class UsageMonitorExtension: DeviceActivityMonitor {
    
    private let store = AppUsageStore.shared
    private let appGroupIdentifier = "group.com.jipengdeng.addictRcvry"
    
    // MARK: - Interval Callbacks
    
    /// Called when a monitoring interval starts (e.g., at midnight)
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        
        print("UsageMonitor: Interval started for \(activity.rawValue)")
        
        // Log interval start
        logEvent("interval_start", activity: activity.rawValue)
    }
    
    /// Called when a monitoring interval ends (e.g., at 11:59 PM)
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        
        print("UsageMonitor: Interval ended for \(activity.rawValue)")
        
        // Log interval end
        logEvent("interval_end", activity: activity.rawValue)
        
        // Trigger data sync notification
        postSyncNotification()
    }
    
    // MARK: - Event Callbacks
    
    /// Called when app usage reaches a defined threshold
    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        
        print("UsageMonitor: Event \(event.rawValue) reached threshold for \(activity.rawValue)")
        
        // Record the threshold event (30 minutes of usage reached)
        recordThresholdReached(event: event, activity: activity)
        
        // Send local notification
        sendUsageThresholdNotification()
    }
    
    /// Called when device activity is about to warn user
    override func intervalWillStartWarning(for activity: DeviceActivityName) {
        super.intervalWillStartWarning(for: activity)
        print("UsageMonitor: Warning - interval will start for \(activity.rawValue)")
    }
    
    /// Called when device activity interval is about to end
    override func intervalWillEndWarning(for activity: DeviceActivityName) {
        super.intervalWillEndWarning(for: activity)
        print("UsageMonitor: Warning - interval will end for \(activity.rawValue)")
    }
    
    // MARK: - Recording Methods
    
    private func recordThresholdReached(event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        // Record 30 minutes of usage when threshold is reached
        let thresholdMinutes = 30
        let now = Date()
        let startTime = now.addingTimeInterval(-Double(thresholdMinutes * 60))
        
        // Since we can't get specific app info in extension, record as general usage
        store.recordAppUsage(
            bundleId: "threshold_\(event.rawValue)",
            appName: "Monitored Apps",
            category: "Screen Time",
            startTime: startTime,
            endTime: now
        )
    }
    
    private func logEvent(_ eventType: String, activity: String) {
        // Store event log for debugging
        let key = "usageMonitor_events"
        var events = UserDefaults(suiteName: appGroupIdentifier)?.array(forKey: key) as? [[String: Any]] ?? []
        
        let event: [String: Any] = [
            "type": eventType,
            "activity": activity,
            "timestamp": Date().timeIntervalSince1970
        ]
        events.append(event)
        
        // Keep only last 100 events
        if events.count > 100 {
            events = Array(events.suffix(100))
        }
        
        UserDefaults(suiteName: appGroupIdentifier)?.set(events, forKey: key)
    }
    
    // MARK: - Notifications
    
    private func sendUsageThresholdNotification() {
        let content = UNMutableNotificationContent()
        content.title = "Screen Time Alert"
        content.body = "You've been using monitored apps for 30 minutes."
        content.sound = .default
        
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil // Deliver immediately
        )
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("Failed to send notification: \(error)")
            }
        }
    }
    
    private func postSyncNotification() {
        // Post notification to trigger data sync in main app
        let key = "pendingSyncNotification"
        UserDefaults(suiteName: appGroupIdentifier)?.set(Date(), forKey: key)
    }
}

// MARK: - UNUserNotificationCenter Import
import UserNotifications
