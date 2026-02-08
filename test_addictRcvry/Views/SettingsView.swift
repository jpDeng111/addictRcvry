import SwiftUI

// MARK: - Settings View
struct SettingsView: View {
    @ObservedObject var authViewModel: AuthViewModel
    @StateObject private var screenTimeAuth = ScreenTimeAuthService.shared
    @StateObject private var scheduleManager = ActivityScheduleManager.shared
    @StateObject private var notificationManager = NotificationManager.shared
    
    @State private var showAppSelection = false
    @State private var showLogoutAlert = false
    @State private var dailySummaryTime = Date()
    @State private var notificationsEnabled = true
    
    var body: some View {
        NavigationView {
            List {
                // Screen Time Section
                Section {
                    // Authorization Status
                    HStack {
                        Label("Screen Time Access", systemImage: "hourglass")
                        Spacer()
                        if screenTimeAuth.isAuthorized {
                            Text("Enabled")
                                .foregroundColor(.green)
                        } else {
                            Button("Enable") {
                                Task {
                                    await screenTimeAuth.requestAuthorization()
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                    }
                    
                    // Monitoring Toggle
                    if screenTimeAuth.isAuthorized {
                        Toggle(isOn: Binding(
                            get: { scheduleManager.isMonitoring },
                            set: { newValue in
                                if newValue {
                                    scheduleManager.startMonitoring(selection: screenTimeAuth.selectedApps)
                                } else {
                                    scheduleManager.stopMonitoring()
                                }
                            }
                        )) {
                            Label("Auto-Tracking", systemImage: "play.circle")
                        }
                        
                        // App Selection
                        Button {
                            showAppSelection = true
                        } label: {
                            HStack {
                                Label("Monitored Apps", systemImage: "app.badge")
                                Spacer()
                                Text("\(screenTimeAuth.selectedAppsCount) selected")
                                    .foregroundColor(.secondary)
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .foregroundColor(.primary)
                    }
                } header: {
                    Text("Screen Time")
                } footer: {
                    if screenTimeAuth.isAuthorized && scheduleManager.isMonitoring {
                        Text("Tracking app usage automatically in the background.")
                    } else if !screenTimeAuth.isAuthorized {
                        Text("Enable Screen Time access to automatically track your app usage.")
                    }
                }
                
                // Notifications Section
                Section {
                    Toggle(isOn: $notificationsEnabled) {
                        Label("Daily Summary", systemImage: "bell.badge")
                    }
                    .onChange(of: notificationsEnabled) { _, enabled in
                        if enabled {
                            Task {
                                let granted = await notificationManager.requestAuthorization()
                                if granted {
                                    notificationManager.scheduleDailySummaryNotification()
                                }
                            }
                        } else {
                            notificationManager.cancelNotification(identifier: "daily_summary")
                        }
                    }
                    
                    if notificationsEnabled {
                        DatePicker(
                            "Summary Time",
                            selection: $dailySummaryTime,
                            displayedComponents: .hourAndMinute
                        )
                        .onChange(of: dailySummaryTime) { _, newTime in
                            let components = Calendar.current.dateComponents([.hour, .minute], from: newTime)
                            notificationManager.scheduleDailySummaryNotification(
                                at: components.hour ?? 21,
                                minute: components.minute ?? 0
                            )
                        }
                    }
                } header: {
                    Text("Notifications")
                } footer: {
                    Text("Receive a daily summary of your screen time usage.")
                }
                
                // Data Section
                Section {
                    NavigationLink {
                        UsageReportView()
                    } label: {
                        Label("Usage Report", systemImage: "chart.bar")
                    }
                    
                    NavigationLink {
                        DataManagementView()
                    } label: {
                        Label("Data Management", systemImage: "externaldrive")
                    }
                } header: {
                    Text("Data")
                }
                
                // Account Section
                Section {
                    if let user = authViewModel.currentUser {
                        HStack {
                            Label("Email", systemImage: "envelope")
                            Spacer()
                            Text(user.email)
                                .foregroundColor(.secondary)
                        }
                        
                        HStack {
                            Label("Username", systemImage: "person")
                            Spacer()
                            Text(user.username)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    Button(role: .destructive) {
                        showLogoutAlert = true
                    } label: {
                        Label("Logout", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                } header: {
                    Text("Account")
                }
                
                // About Section
                Section {
                    HStack {
                        Label("Version", systemImage: "info.circle")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.secondary)
                    }
                } header: {
                    Text("About")
                }
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showAppSelection) {
                AppSelectionView(authService: screenTimeAuth)
            }
            .alert("Logout", isPresented: $showLogoutAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Logout", role: .destructive) {
                    // Stop monitoring before logout
                    scheduleManager.stopMonitoring()
                    authViewModel.logout()
                }
            } message: {
                Text("Are you sure you want to logout?")
            }
            .onAppear {
                setupInitialValues()
            }
        }
    }
    
    private func setupInitialValues() {
        // Set default daily summary time to 9 PM
        var components = DateComponents()
        components.hour = 21
        components.minute = 0
        if let date = Calendar.current.date(from: components) {
            dailySummaryTime = date
        }
        
        notificationsEnabled = notificationManager.isAuthorized
    }
}

// MARK: - Data Management View
struct DataManagementView: View {
    @StateObject private var store = AppUsageStore.shared
    @State private var showClearAlert = false
    @State private var showSyncStatus = false
    
    var body: some View {
        List {
            Section {
                HStack {
                    Label("Stored Days", systemImage: "calendar")
                    Spacer()
                    Text("\(store.getAllDailySummaries().count)")
                        .foregroundColor(.secondary)
                }
                
                if let lastSync = store.getLastSyncDate() {
                    HStack {
                        Label("Last Sync", systemImage: "arrow.triangle.2.circlepath")
                        Spacer()
                        Text(lastSync, style: .relative)
                            .foregroundColor(.secondary)
                    }
                }
            } header: {
                Text("Storage")
            }
            
            Section {
                Button {
                    syncData()
                } label: {
                    Label("Sync to Server", systemImage: "icloud.and.arrow.up")
                }
                
                Button(role: .destructive) {
                    showClearAlert = true
                } label: {
                    Label("Clear All Data", systemImage: "trash")
                }
            } header: {
                Text("Actions")
            } footer: {
                Text("Syncing uploads your usage data to the server for backup and cross-device access.")
            }
        }
        .navigationTitle("Data Management")
        .alert("Clear All Data", isPresented: $showClearAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Clear", role: .destructive) {
                store.clearAllData()
            }
        } message: {
            Text("This will permanently delete all stored usage data. This action cannot be undone.")
        }
    }
    
    private func syncData() {
        // TODO: Implement sync to backend
        store.updateLastSyncDate()
    }
}

// MARK: - Extension for StateObject with shared instance
extension AppUsageStore: ObservableObject {}

#Preview {
    SettingsView(authViewModel: AuthViewModel())
}
