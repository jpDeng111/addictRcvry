import Foundation
import UserNotifications
import UIKit

// MARK: - Notification Manager
class NotificationManager: NSObject, ObservableObject {
    static let shared = NotificationManager()
    
    @Published var isAuthorized: Bool = false
    @Published var pendingNotifications: [UNNotificationRequest] = []
    
    private let store = AppUsageStore.shared
    private let notificationCenter = UNUserNotificationCenter.current()
    
    private override init() {
        super.init()
        notificationCenter.delegate = self
        checkAuthorizationStatus()
    }
    
    // MARK: - Authorization
    
    func checkAuthorizationStatus() {
        notificationCenter.getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                self?.isAuthorized = settings.authorizationStatus == .authorized
            }
        }
    }
    
    func requestAuthorization() async -> Bool {
        do {
            let granted = try await notificationCenter.requestAuthorization(options: [.alert, .sound, .badge])
            await MainActor.run {
                self.isAuthorized = granted
            }
            return granted
        } catch {
            print("Notification authorization error: \(error)")
            return false
        }
    }
    
    // MARK: - Daily Summary Notification
    
    func scheduleDailySummaryNotification(at hour: Int = 21, minute: Int = 0) {
        // Remove existing daily summary notifications
        notificationCenter.removePendingNotificationRequests(withIdentifiers: ["daily_summary"])
        
        var dateComponents = DateComponents()
        dateComponents.hour = hour
        dateComponents.minute = minute
        
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        
        let content = UNMutableNotificationContent()
        content.title = "Daily Screen Time Summary"
        content.body = generateDailySummaryBody()
        content.sound = .default
        content.categoryIdentifier = "DAILY_SUMMARY"
        
        let request = UNNotificationRequest(
            identifier: "daily_summary",
            content: content,
            trigger: trigger
        )
        
        notificationCenter.add(request) { error in
            if let error = error {
                print("Failed to schedule daily summary: \(error)")
            } else {
                print("Daily summary scheduled for \(hour):\(String(format: "%02d", minute))")
            }
        }
    }
    
    private func generateDailySummaryBody() -> String {
        let summary = store.getTodaySummary()
        let totalTime = summary.formattedTotalDuration
        let appCount = summary.appRecords.count
        
        if appCount == 0 {
            return "No screen time recorded today. Great job! 🎉"
        }
        
        let topApp = summary.topApps.first?.appName ?? "Apps"
        return "You used your phone for \(totalTime) today across \(appCount) apps. Top: \(topApp)"
    }
    
    // MARK: - Usage Threshold Notification
    
    func sendUsageThresholdNotification(appName: String, duration: String) {
        let content = UNMutableNotificationContent()
        content.title = "Screen Time Alert"
        content.body = "You've spent \(duration) on \(appName)"
        content.sound = .default
        
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        
        notificationCenter.add(request)
    }
    
    // MARK: - Goal Achievement Notification
    
    func sendGoalAchievedNotification() {
        let content = UNMutableNotificationContent()
        content.title = "Goal Achieved! 🎉"
        content.body = "You've stayed within your screen time goal today!"
        content.sound = .default
        
        let request = UNNotificationRequest(
            identifier: "goal_achieved_\(Date().timeIntervalSince1970)",
            content: content,
            trigger: nil
        )
        
        notificationCenter.add(request)
    }
    
    // MARK: - Limit Exceeded Notification
    
    func sendLimitExceededNotification(limit: String, current: String) {
        let content = UNMutableNotificationContent()
        content.title = "Screen Time Limit Exceeded"
        content.body = "You've exceeded your \(limit) limit. Current: \(current)"
        content.sound = .default
        
        let request = UNNotificationRequest(
            identifier: "limit_exceeded_\(Date().timeIntervalSince1970)",
            content: content,
            trigger: nil
        )
        
        notificationCenter.add(request)
    }
    
    // MARK: - Reminder Notification
    
    func scheduleReminderNotification(title: String, body: String, after seconds: TimeInterval) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: trigger
        )
        
        notificationCenter.add(request)
    }
    
    // MARK: - Cancel Notifications
    
    func cancelAllNotifications() {
        notificationCenter.removeAllPendingNotificationRequests()
        notificationCenter.removeAllDeliveredNotifications()
    }
    
    func cancelNotification(identifier: String) {
        notificationCenter.removePendingNotificationRequests(withIdentifiers: [identifier])
    }
    
    // MARK: - Get Pending Notifications
    
    func fetchPendingNotifications() async {
        let requests = await notificationCenter.pendingNotificationRequests()
        await MainActor.run {
            self.pendingNotifications = requests
        }
    }
    
    // MARK: - Update Daily Summary Content
    
    func updateDailySummaryContent() {
        // Update the content of the scheduled daily summary
        notificationCenter.getPendingNotificationRequests { [weak self] requests in
            guard let self = self,
                  let dailySummary = requests.first(where: { $0.identifier == "daily_summary" }),
                  let trigger = dailySummary.trigger as? UNCalendarNotificationTrigger else {
                return
            }
            
            let content = UNMutableNotificationContent()
            content.title = "Daily Screen Time Summary"
            content.body = self.generateDailySummaryBody()
            content.sound = .default
            
            let request = UNNotificationRequest(
                identifier: "daily_summary",
                content: content,
                trigger: trigger
            )
            
            self.notificationCenter.add(request)
        }
    }
}

// MARK: - UNUserNotificationCenterDelegate
extension NotificationManager: UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show notification even when app is in foreground
        completionHandler([.banner, .sound, .badge])
    }
    
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        // Handle notification tap
        let identifier = response.notification.request.identifier
        print("User tapped notification: \(identifier)")
        
        // Post notification for app to handle navigation
        NotificationCenter.default.post(
            name: NSNotification.Name("NotificationTapped"),
            object: nil,
            userInfo: ["identifier": identifier]
        )
        
        completionHandler()
    }
}
