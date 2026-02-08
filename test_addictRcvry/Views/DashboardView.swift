import SwiftUI

struct DashboardView: View {
    @ObservedObject var viewModel: ScreenTimeViewModel
    @ObservedObject var screenTimeService: ScreenTimeService
    @ObservedObject var authViewModel: AuthViewModel
    @StateObject private var screenTimeAuth = ScreenTimeAuthService.shared
    @StateObject private var scheduleManager = ActivityScheduleManager.shared
    
    private let usageStore = AppUsageStore.shared
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Screen Time Authorization Banner (if not authorized)
                    if !screenTimeAuth.isAuthorized {
                        ScreenTimeAuthBanner()
                    }
                    
                    // Auto-Tracking Status Card
                    if screenTimeAuth.isAuthorized {
                        MonitoringStatusCard(
                            scheduleManager: scheduleManager,
                            authService: screenTimeAuth
                        )
                    }
                    
                    // Today's Summary Card
                    TodaySummaryCard(
                        stats: viewModel.todayStats,
                        localTotal: screenTimeService.todayTotalSeconds,
                        autoTrackedTotal: usageStore.getTodayTotalSeconds(),
                        isAutoTracking: scheduleManager.isMonitoring
                    )
                    
                    // Quick Actions
                    QuickActionsSection(screenTimeService: screenTimeService)
                    
                    // Auto-tracked Apps
                    if scheduleManager.isMonitoring {
                        let todayApps = usageStore.getTodayAppUsage()
                        if !todayApps.isEmpty {
                            AutoTrackedAppsSection(apps: todayApps)
                        }
                    }
                    
                    // Top Apps Today (from API)
                    if let apps = viewModel.todayStats?.apps, !apps.isEmpty {
                        TopAppsSection(apps: Array(apps.prefix(5)))
                    }
                    
                    // Categories Breakdown
                    if let categories = viewModel.todayStats?.categories, !categories.isEmpty {
                        CategoriesSection(categories: categories)
                    }
                }
                .padding()
            }
            .navigationTitle("Dashboard")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button(action: {
                            Task {
                                await viewModel.refresh()
                            }
                        }) {
                            Label("Refresh", systemImage: "arrow.clockwise")
                        }
                        
                        Divider()
                        
                        Button(role: .destructive, action: {
                            authViewModel.logout()
                        }) {
                            Label("Logout", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .refreshable {
                await viewModel.refresh()
            }
            .onAppear {
                Task {
                    await viewModel.fetchTodayStats()
                }
            }
        }
    }
}

// MARK: - Screen Time Auth Banner
struct ScreenTimeAuthBanner: View {
    @StateObject private var screenTimeAuth = ScreenTimeAuthService.shared
    
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "clock.badge.exclamationmark")
                    .font(.title2)
                    .foregroundColor(.orange)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Enable Auto Tracking")
                        .font(.headline)
                    Text("Automatically track your screen time")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            
            Button {
                Task {
                    await screenTimeAuth.requestAuthorization()
                }
            } label: {
                Text("Enable")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.orange.opacity(0.1))
        )
    }
}

// MARK: - Auto-Tracked Apps Section
struct AutoTrackedAppsSection: View {
    let apps: [AppUsageRecord]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Auto-Tracked Apps")
                    .font(.headline)
                
                Spacer()
                
                Text("Auto")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.green.opacity(0.2))
                    .foregroundColor(.green)
                    .cornerRadius(4)
            }
            
            VStack(spacing: 8) {
                ForEach(apps.prefix(5)) { app in
                    HStack {
                        Circle()
                            .fill(.green)
                            .frame(width: 8, height: 8)
                        
                        Text(app.appName)
                            .lineLimit(1)
                        
                        Spacer()
                        
                        Text(app.formattedDuration)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.green.opacity(0.05))
            )
        }
    }
}

// MARK: - Today Summary Card
struct TodaySummaryCard: View {
    let stats: TodayStats?
    let localTotal: Int
    let autoTrackedTotal: Int
    let isAutoTracking: Bool
    
    var displayDuration: String {
        // Prefer auto-tracked data if available
        if autoTrackedTotal > 0 {
            let hours = autoTrackedTotal / 3600
            let minutes = (autoTrackedTotal % 3600) / 60
            if hours > 0 {
                return "\(hours)h \(minutes)m"
            } else {
                return "\(minutes)m"
            }
        } else if let stats = stats {
            return stats.formattedTotalDuration
        }
        return formatDuration(localTotal)
    }
    
    var isAutoTracked: Bool {
        isAutoTracking && autoTrackedTotal > 0
    }
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("Today's Screen Time")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        if isAutoTracked {
                            Text("Auto")
                                .font(.caption2)
                                .fontWeight(.medium)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.green.opacity(0.2))
                                .foregroundColor(.green)
                                .cornerRadius(4)
                        }
                    }
                    
                    Text(displayDuration)
                        .font(.system(size: 42, weight: .bold, design: .rounded))
                        .foregroundStyle(.blue)
                }
                
                Spacer()
                
                Image(systemName: isAutoTracked ? "clock.badge.checkmark" : "clock.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(isAutoTracked ? .green.opacity(0.3) : .blue.opacity(0.3))
            }
            
            if let stats = stats {
                HStack(spacing: 20) {
                    StatItem(title: "Sessions", value: "\(stats.recordCount)")
                    StatItem(title: "Apps", value: "\(stats.apps.count)")
                    StatItem(title: "Categories", value: "\(stats.categories.count)")
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.blue.opacity(0.1))
        )
    }
}

struct StatItem: View {
    let title: String
    let value: String
    
    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2)
                .fontWeight(.semibold)
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Quick Actions
struct QuickActionsSection: View {
    @ObservedObject var screenTimeService: ScreenTimeService
    @State private var showingQuickLog = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quick Actions")
                .font(.headline)
            
            HStack(spacing: 12) {
                // Current Session Status
                if screenTimeService.isTracking, let session = screenTimeService.currentSession {
                    VStack(spacing: 8) {
                        HStack {
                            Circle()
                                .fill(.green)
                                .frame(width: 8, height: 8)
                            Text("Tracking: \(session.appName)")
                                .font(.caption)
                                .lineLimit(1)
                        }
                        Text(session.formattedDuration)
                            .font(.title2)
                            .fontWeight(.bold)
                            .monospacedDigit()
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(.green.opacity(0.1))
                    )
                } else {
                    Button(action: {
                        showingQuickLog = true
                    }) {
                        VStack(spacing: 8) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                            Text("Quick Log")
                                .font(.caption)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.gray.opacity(0.1))
                        )
                    }
                    .foregroundColor(.primary)
                }
            }
        }
        .sheet(isPresented: $showingQuickLog) {
            QuickLogSheet(screenTimeService: screenTimeService, isPresented: $showingQuickLog)
        }
    }
}

// MARK: - Quick Log Sheet
struct QuickLogSheet: View {
    @ObservedObject var screenTimeService: ScreenTimeService
    @Binding var isPresented: Bool
    
    @State private var appName = ""
    @State private var selectedCategory: AppCategory = .other
    @State private var minutes = 30
    @State private var isLoading = false
    
    var body: some View {
        NavigationView {
            Form {
                Section("App Details") {
                    TextField("App Name", text: $appName)
                    
                    Picker("Category", selection: $selectedCategory) {
                        ForEach(AppCategory.allCases, id: \.self) { category in
                            Label(category.rawValue, systemImage: category.icon)
                                .tag(category)
                        }
                    }
                }
                
                Section("Duration") {
                    Stepper("\(minutes) minutes", value: $minutes, in: 1...480, step: 5)
                    
                    HStack {
                        ForEach([15, 30, 60, 120], id: \.self) { preset in
                            Button("\(preset)m") {
                                minutes = preset
                            }
                            .buttonStyle(.bordered)
                            .tint(minutes == preset ? .blue : .gray)
                        }
                    }
                }
                
                Section {
                    Button(action: logTime) {
                        HStack {
                            Spacer()
                            if isLoading {
                                ProgressView()
                            } else {
                                Text("Log Screen Time")
                                    .fontWeight(.semibold)
                            }
                            Spacer()
                        }
                    }
                    .disabled(appName.isEmpty || isLoading)
                }
            }
            .navigationTitle("Quick Log")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        isPresented = false
                    }
                }
            }
        }
    }
    
    private func logTime() {
        isLoading = true
        Task {
            do {
                try await screenTimeService.logScreenTime(
                    appName: appName,
                    category: selectedCategory,
                    minutes: minutes
                )
                isPresented = false
            } catch {
                print("Error logging time: \(error)")
            }
            isLoading = false
        }
    }
}

// MARK: - Top Apps Section
struct TopAppsSection: View {
    let apps: [AppUsage]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Top Apps Today")
                .font(.headline)
            
            VStack(spacing: 8) {
                ForEach(apps) { app in
                    AppUsageRow(app: app)
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.gray.opacity(0.05))
            )
        }
    }
}

struct AppUsageRow: View {
    let app: AppUsage
    
    var categoryColor: Color {
        if let category = AppCategory(rawValue: app.category) {
            switch category.color {
            case "blue": return .blue
            case "purple": return .purple
            case "green": return .green
            case "orange": return .orange
            case "cyan": return .cyan
            case "red": return .red
            case "pink": return .pink
            case "gray": return .gray
            default: return .secondary
            }
        }
        return .secondary
    }
    
    var body: some View {
        HStack {
            Circle()
                .fill(categoryColor)
                .frame(width: 8, height: 8)
            
            Text(app.appName)
                .lineLimit(1)
            
            Spacer()
            
            Text(app.formattedDuration)
                .foregroundColor(.secondary)
            
            Text("\(app.percentage)%")
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 40, alignment: .trailing)
        }
    }
}

// MARK: - Categories Section
struct CategoriesSection: View {
    let categories: [CategoryUsage]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("By Category")
                .font(.headline)
            
            VStack(spacing: 8) {
                ForEach(categories) { category in
                    CategoryUsageRow(category: category)
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.gray.opacity(0.05))
            )
        }
    }
}

struct CategoryUsageRow: View {
    let category: CategoryUsage
    
    var categoryIcon: String {
        AppCategory(rawValue: category.category)?.icon ?? "app.fill"
    }
    
    var body: some View {
        HStack {
            Image(systemName: categoryIcon)
                .foregroundColor(.blue)
                .frame(width: 24)
            
            Text(category.category)
            
            Spacer()
            
            Text(category.formattedDuration)
                .foregroundColor(.secondary)
            
            // Progress bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 4)
                    
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.blue)
                        .frame(width: geo.size.width * CGFloat(category.percentage) / 100, height: 4)
                }
            }
            .frame(width: 60, height: 4)
        }
    }
}

#Preview {
    DashboardView(
        viewModel: ScreenTimeViewModel(),
        screenTimeService: ScreenTimeService.shared,
        authViewModel: AuthViewModel()
    )
}
