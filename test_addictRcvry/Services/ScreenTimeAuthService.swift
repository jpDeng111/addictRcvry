import Foundation
import FamilyControls
import ManagedSettings
import Combine

// MARK: - Screen Time Authorization Service
@MainActor
class ScreenTimeAuthService: ObservableObject {
    static let shared = ScreenTimeAuthService()
    
    @Published var authorizationStatus: AuthorizationStatus = .notDetermined
    @Published var selectedApps: FamilyActivitySelection = FamilyActivitySelection()
    @Published var isAuthorized: Bool = false
    @Published var errorMessage: String?
    
    private let authCenter = AuthorizationCenter.shared
    private let store = AppUsageStore.shared
    private var cancellables = Set<AnyCancellable>()
    
    enum AuthorizationStatus {
        case notDetermined
        case authorized
        case denied
        case error(String)
        
        var description: String {
            switch self {
            case .notDetermined:
                return "Not Determined"
            case .authorized:
                return "Authorized"
            case .denied:
                return "Denied"
            case .error(let message):
                return "Error: \(message)"
            }
        }
    }
    
    private init() {
        setupObservers()
        checkAuthorizationStatus()
        loadSavedSelection()
    }
    
    // MARK: - Setup
    
    private func setupObservers() {
        authCenter.$authorizationStatus
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateAuthorizationStatus()
            }
            .store(in: &cancellables)
    }
    
    private func updateAuthorizationStatus() {
        let status = authCenter.authorizationStatus
        switch status {
        case .notDetermined:
            authorizationStatus = .notDetermined
            isAuthorized = false
        case .approved:
            authorizationStatus = .authorized
            isAuthorized = true
        case .denied:
            authorizationStatus = .denied
            isAuthorized = false
        @unknown default:
            authorizationStatus = .notDetermined
            isAuthorized = false
        }
    }
    
    // MARK: - Authorization
    
    func checkAuthorizationStatus() {
        updateAuthorizationStatus()
    }
    
    func requestAuthorization() async {
        do {
            try await authCenter.requestAuthorization(for: .individual)
            await MainActor.run {
                self.authorizationStatus = .authorized
                self.isAuthorized = true
                self.errorMessage = nil
            }
        } catch {
            await MainActor.run {
                self.authorizationStatus = .error(error.localizedDescription)
                self.isAuthorized = false
                self.errorMessage = error.localizedDescription
            }
            print("Screen Time authorization failed: \(error)")
        }
    }
    
    // MARK: - App Selection
    
    private let selectionKey = "selectedFamilyActivitySelection"
    
    func saveSelection() {
        // Save to UserDefaults for persistence
        if let encoded = try? JSONEncoder().encode(selectedApps) {
            UserDefaults.standard.set(encoded, forKey: selectionKey)
        }
        
        // Extract app info and save to shared store
        updateMonitoredAppsFromSelection()
    }
    
    func loadSavedSelection() {
        if let data = UserDefaults.standard.data(forKey: selectionKey),
           let decoded = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) {
            selectedApps = decoded
        }
    }
    
    private func updateMonitoredAppsFromSelection() {
        var monitoredApps: [MonitoredAppInfo] = []
        
        // Extract application tokens
        for appToken in selectedApps.applicationTokens {
            // Note: We can't get bundle ID directly from token in extension
            // We'll use a placeholder and update when we get actual data
            let appInfo = MonitoredAppInfo(
                bundleId: appToken.hashValue.description,
                displayName: "App \(appToken.hashValue)",
                category: "Other"
            )
            monitoredApps.append(appInfo)
        }
        
        // Extract category tokens
        for categoryToken in selectedApps.categoryTokens {
            let appInfo = MonitoredAppInfo(
                bundleId: "category_\(categoryToken.hashValue)",
                displayName: "Category \(categoryToken.hashValue)",
                category: "Category"
            )
            monitoredApps.append(appInfo)
        }
        
        store.saveMonitoredApps(monitoredApps)
    }
    
    func clearSelection() {
        selectedApps = FamilyActivitySelection()
        UserDefaults.standard.removeObject(forKey: selectionKey)
        store.saveMonitoredApps([])
    }
    
    // MARK: - Status Helpers
    
    var hasSelectedApps: Bool {
        !selectedApps.applicationTokens.isEmpty || !selectedApps.categoryTokens.isEmpty
    }
    
    var selectedAppsCount: Int {
        selectedApps.applicationTokens.count + selectedApps.categoryTokens.count
    }
}
