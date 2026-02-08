import SwiftUI
import FamilyControls

// MARK: - App Selection View
struct AppSelectionView: View {
    @ObservedObject var authService: ScreenTimeAuthService
    @Environment(\.dismiss) private var dismiss
    
    @State private var isPickerPresented = false
    
    var body: some View {
        NavigationView {
            List {
                Section {
                    Button {
                        isPickerPresented = true
                    } label: {
                        HStack {
                            Image(systemName: "plus.circle.fill")
                                .foregroundColor(.blue)
                            Text("Select Apps to Monitor")
                        }
                    }
                } header: {
                    Text("App Selection")
                } footer: {
                    Text("Choose which apps you want to track automatically.")
                }
                
                if authService.hasSelectedApps {
                    Section {
                        HStack {
                            Image(systemName: "app.badge.checkmark")
                                .foregroundColor(.green)
                            Text("\(authService.selectedAppsCount) apps/categories selected")
                                .foregroundColor(.secondary)
                        }
                        
                        Button(role: .destructive) {
                            authService.clearSelection()
                        } label: {
                            HStack {
                                Image(systemName: "trash")
                                Text("Clear Selection")
                            }
                        }
                    } header: {
                        Text("Current Selection")
                    }
                }
                
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Apps are tracked automatically", systemImage: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        Label("Usage data is stored locally", systemImage: "lock.shield.fill")
                            .foregroundColor(.blue)
                        Label("Daily summaries at 9 PM", systemImage: "bell.fill")
                            .foregroundColor(.orange)
                    }
                    .font(.footnote)
                    .padding(.vertical, 4)
                } header: {
                    Text("How It Works")
                }
            }
            .navigationTitle("Monitor Apps")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        authService.saveSelection()
                        dismiss()
                    }
                }
            }
            .familyActivityPicker(
                isPresented: $isPickerPresented,
                selection: $authService.selectedApps
            )
        }
    }
}

// MARK: - Screen Time Permission View
struct ScreenTimePermissionView: View {
    @ObservedObject var authService: ScreenTimeAuthService
    @State private var isRequesting = false
    
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "hourglass.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(.blue.gradient)
            
            VStack(spacing: 8) {
                Text("Screen Time Access")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Text("Allow access to automatically track your app usage and help you manage your screen time.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            
            VStack(spacing: 12) {
                FeatureRow(icon: "chart.bar.fill", title: "Automatic Tracking", description: "Track app usage in the background")
                FeatureRow(icon: "bell.fill", title: "Daily Summaries", description: "Get notified about your daily usage")
                FeatureRow(icon: "lock.shield.fill", title: "Privacy First", description: "All data stays on your device")
            }
            .padding()
            
            Spacer()
            
            Button {
                isRequesting = true
                Task {
                    await authService.requestAuthorization()
                    isRequesting = false
                }
            } label: {
                HStack {
                    if isRequesting {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text("Enable Screen Time")
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue)
                .foregroundColor(.white)
                .cornerRadius(12)
            }
            .disabled(isRequesting)
            .padding(.horizontal)
            
            if let error = authService.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
                    .padding(.horizontal)
            }
            
            Spacer()
        }
        .padding()
    }
}

// MARK: - Feature Row
struct FeatureRow: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(.blue)
                .frame(width: 40)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
    }
}

// MARK: - Monitoring Status Card
struct MonitoringStatusCard: View {
    @ObservedObject var scheduleManager: ActivityScheduleManager
    @ObservedObject var authService: ScreenTimeAuthService
    
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Auto-Tracking")
                        .font(.headline)
                    
                    Text(scheduleManager.isMonitoring ? "Active" : "Inactive")
                        .font(.subheadline)
                        .foregroundColor(scheduleManager.isMonitoring ? .green : .secondary)
                }
                
                Spacer()
                
                Circle()
                    .fill(scheduleManager.isMonitoring ? Color.green : Color.gray)
                    .frame(width: 12, height: 12)
            }
            
            if scheduleManager.isMonitoring {
                Divider()
                
                HStack {
                    Label("\(authService.selectedAppsCount) apps", systemImage: "app.badge")
                    Spacer()
                    if let duration = scheduleManager.monitoringDuration {
                        Label(duration, systemImage: "clock")
                    }
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
        )
    }
}

#Preview {
    AppSelectionView(authService: ScreenTimeAuthService.shared)
}
