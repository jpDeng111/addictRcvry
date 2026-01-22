import Foundation
import Combine

// MARK: - Screen Time Service
class ScreenTimeService: ObservableObject {
    static let shared = ScreenTimeService()
    
    @Published var isTracking = false
    @Published var currentSession: TrackingSession?
    @Published var todayTotalSeconds: Int = 0
    
    private var timer: Timer?
    private var startTime: Date?
    private var cancellables = Set<AnyCancellable>()
    
    private init() {
        loadTodayTotal()
    }
    
    // MARK: - Tracking Session
    
    struct TrackingSession {
        let appName: String
        let category: AppCategory
        let startTime: Date
        var elapsedSeconds: Int = 0
        
        var formattedDuration: String {
            formatDuration(elapsedSeconds)
        }
    }
    
    // MARK: - Start/Stop Tracking
    
    func startTracking(appName: String, category: AppCategory) {
        guard !isTracking else { return }
        
        startTime = Date()
        currentSession = TrackingSession(
            appName: appName,
            category: category,
            startTime: Date()
        )
        isTracking = true
        
        // Start timer to update elapsed time
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateElapsedTime()
        }
    }
    
    func stopTracking() async throws {
        guard isTracking, let session = currentSession, let start = startTime else { return }
        
        timer?.invalidate()
        timer = nil
        
        let endTime = Date()
        let duration = Int(endTime.timeIntervalSince(start))
        
        // Save to server
        if APIService.shared.isLoggedIn {
            _ = try await APIService.shared.createRecord(
                appName: session.appName,
                bundleId: nil,
                category: session.category.rawValue,
                duration: duration,
                startTime: start,
                endTime: endTime
            )
        }
        
        // Save locally
        saveTodayTotal(todayTotalSeconds + duration)
        todayTotalSeconds += duration
        
        // Reset state
        isTracking = false
        currentSession = nil
        startTime = nil
    }
    
    func cancelTracking() {
        timer?.invalidate()
        timer = nil
        isTracking = false
        currentSession = nil
        startTime = nil
    }
    
    private func updateElapsedTime() {
        guard let start = startTime else { return }
        let elapsed = Int(Date().timeIntervalSince(start))
        currentSession?.elapsedSeconds = elapsed
        objectWillChange.send()
    }
    
    // MARK: - Quick Log (without real-time tracking)
    
    func logScreenTime(appName: String, category: AppCategory, minutes: Int) async throws {
        let duration = minutes * 60
        let endTime = Date()
        let startTime = endTime.addingTimeInterval(-TimeInterval(duration))
        
        if APIService.shared.isLoggedIn {
            _ = try await APIService.shared.createRecord(
                appName: appName,
                bundleId: nil,
                category: category.rawValue,
                duration: duration,
                startTime: startTime,
                endTime: endTime
            )
        }
        
        saveTodayTotal(todayTotalSeconds + duration)
        todayTotalSeconds += duration
    }
    
    // MARK: - Local Storage
    
    private func loadTodayTotal() {
        let today = getTodayKey()
        todayTotalSeconds = UserDefaults.standard.integer(forKey: "screenTime_\(today)")
    }
    
    private func saveTodayTotal(_ seconds: Int) {
        let today = getTodayKey()
        UserDefaults.standard.set(seconds, forKey: "screenTime_\(today)")
    }
    
    private func getTodayKey() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }
    
    // MARK: - Formatted Values
    
    var formattedTodayTotal: String {
        formatDuration(todayTotalSeconds)
    }
}

// MARK: - Helper Functions

func formatDuration(_ seconds: Int) -> String {
    let hours = seconds / 3600
    let minutes = (seconds % 3600) / 60
    let secs = seconds % 60
    
    if hours > 0 {
        return String(format: "%dh %dm", hours, minutes)
    } else if minutes > 0 {
        return String(format: "%dm %ds", minutes, secs)
    } else {
        return String(format: "%ds", secs)
    }
}

func formatDurationShort(_ seconds: Int) -> String {
    let hours = seconds / 3600
    let minutes = (seconds % 3600) / 60
    
    if hours > 0 {
        return String(format: "%dh %dm", hours, minutes)
    } else {
        return String(format: "%dm", minutes)
    }
}
