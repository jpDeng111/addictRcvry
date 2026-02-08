import SwiftUI
import DeviceActivity

// MARK: - Usage Report View
/// Displays app usage data from the Screen Time API
struct UsageReportView: View {
    @StateObject private var store = UsageReportStore()
    @State private var selectedTimeRange: TimeRange = .today
    
    enum TimeRange: String, CaseIterable {
        case today = "Today"
        case week = "This Week"
        
        var icon: String {
            switch self {
            case .today: return "sun.max.fill"
            case .week: return "calendar"
            }
        }
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Time Range Picker
                Picker("Time Range", selection: $selectedTimeRange) {
                    ForEach(TimeRange.allCases, id: \.self) { range in
                        Label(range.rawValue, systemImage: range.icon)
                            .tag(range)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                
                // Usage Summary Card
                UsageSummaryCard(
                    totalTime: store.totalTime,
                    appCount: store.appCount,
                    trend: store.trend
                )
                .padding(.horizontal)
                
                // Top Apps Section
                if !store.topApps.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Top Apps")
                            .font(.headline)
                            .padding(.horizontal)
                        
                        ForEach(store.topApps) { app in
                            ReportAppUsageRow(app: app)
                                .padding(.horizontal)
                        }
                    }
                }
                
                // Categories Section
                if !store.categories.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("By Category")
                            .font(.headline)
                            .padding(.horizontal)
                        
                        CategoryBreakdownChart(categories: store.categories)
                            .frame(height: 200)
                            .padding(.horizontal)
                    }
                }
            }
            .padding(.vertical)
        }
        .navigationTitle("Usage Report")
        .onAppear {
            store.loadData(for: selectedTimeRange)
        }
        .onChange(of: selectedTimeRange) { _, newValue in
            store.loadData(for: newValue)
        }
        .refreshable {
            store.loadData(for: selectedTimeRange)
        }
    }
}

// MARK: - Usage Report Store
class UsageReportStore: ObservableObject {
    @Published var totalTime: String = "0h 0m"
    @Published var appCount: Int = 0
    @Published var trend: Double = 0
    @Published var topApps: [AppUsageItem] = []
    @Published var categories: [CategoryItem] = []
    
    private let appUsageStore = AppUsageStore.shared
    
    struct AppUsageItem: Identifiable {
        let id = UUID()
        let name: String
        let duration: String
        let category: String
        let percentage: Double
    }
    
    struct CategoryItem: Identifiable {
        let id = UUID()
        let name: String
        let duration: String
        let percentage: Double
        let color: Color
    }
    
    func loadData(for timeRange: UsageReportView.TimeRange) {
        switch timeRange {
        case .today:
            loadTodayData()
        case .week:
            loadWeeklyData()
        }
    }
    
    private func loadTodayData() {
        let summary = appUsageStore.getTodaySummary()
        
        totalTime = summary.formattedTotalDuration
        appCount = summary.appRecords.count
        
        // Calculate top apps
        topApps = summary.topApps.prefix(5).map { record in
            let percentage = summary.totalSeconds > 0 
                ? Double(record.totalSeconds) / Double(summary.totalSeconds) * 100 
                : 0
            
            return AppUsageItem(
                name: record.appName,
                duration: record.formattedDuration,
                category: record.category,
                percentage: percentage
            )
        }
        
        // Calculate categories
        var categoryTotals: [String: Int] = [:]
        for record in summary.appRecords {
            categoryTotals[record.category, default: 0] += record.totalSeconds
        }
        
        let colors: [Color] = [.blue, .green, .orange, .purple, .pink, .cyan]
        categories = categoryTotals.enumerated().map { index, item in
            let percentage = summary.totalSeconds > 0 
                ? Double(item.value) / Double(summary.totalSeconds) * 100 
                : 0
            
            return CategoryItem(
                name: item.key,
                duration: formatDuration(item.value),
                percentage: percentage,
                color: colors[index % colors.count]
            )
        }.sorted { $0.percentage > $1.percentage }
    }
    
    private func loadWeeklyData() {
        let (total, _, summaries) = appUsageStore.getWeeklyStats()
        
        totalTime = formatDuration(total)
        
        // Aggregate all apps from the week
        var appTotals: [String: (seconds: Int, category: String)] = [:]
        for summary in summaries {
            for record in summary.appRecords {
                let existing = appTotals[record.appName] ?? (0, record.category)
                appTotals[record.appName] = (existing.seconds + record.totalSeconds, record.category)
            }
        }
        
        appCount = appTotals.count
        
        topApps = appTotals.sorted { $0.value.seconds > $1.value.seconds }
            .prefix(5)
            .map { item in
                let percentage = total > 0 ? Double(item.value.seconds) / Double(total) * 100 : 0
                return AppUsageItem(
                    name: item.key,
                    duration: formatDuration(item.value.seconds),
                    category: item.value.category,
                    percentage: percentage
                )
            }
        
        // Categories for the week
        var categoryTotals: [String: Int] = [:]
        for (_, value) in appTotals {
            categoryTotals[value.category, default: 0] += value.seconds
        }
        
        let colors: [Color] = [.blue, .green, .orange, .purple, .pink, .cyan]
        categories = categoryTotals.enumerated().map { index, item in
            let percentage = total > 0 ? Double(item.value) / Double(total) * 100 : 0
            return CategoryItem(
                name: item.key,
                duration: formatDuration(item.value),
                percentage: percentage,
                color: colors[index % colors.count]
            )
        }.sorted { $0.percentage > $1.percentage }
    }
    
    private func formatDuration(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}

// MARK: - Usage Summary Card
struct UsageSummaryCard: View {
    let totalTime: String
    let appCount: Int
    let trend: Double
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Total Screen Time")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Text(totalTime)
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                }
                
                Spacer()
                
                Image(systemName: "iphone")
                    .font(.system(size: 40))
                    .foregroundStyle(.blue.gradient)
            }
            
            HStack {
                StatPill(icon: "app.badge", value: "\(appCount)", label: "Apps")
                Spacer()
                if trend != 0 {
                    StatPill(
                        icon: trend > 0 ? "arrow.up.right" : "arrow.down.right",
                        value: String(format: "%.0f%%", abs(trend)),
                        label: "vs yesterday"
                    )
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
        )
    }
}

// MARK: - Stat Pill
struct StatPill: View {
    let icon: String
    let value: String
    let label: String
    
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption)
            Text(value)
                .fontWeight(.semibold)
            Text(label)
                .foregroundColor(.secondary)
        }
        .font(.caption)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(.systemGray6))
        .cornerRadius(20)
    }
}

// MARK: - Report App Usage Row
struct ReportAppUsageRow: View {
    let app: UsageReportStore.AppUsageItem
    
    var body: some View {
        HStack(spacing: 12) {
            // App Icon placeholder
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.blue.opacity(0.2))
                .frame(width: 40, height: 40)
                .overlay(
                    Image(systemName: "app.fill")
                        .foregroundColor(.blue)
                )
            
            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text(app.category)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 2) {
                Text(app.duration)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text(String(format: "%.0f%%", app.percentage))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
        )
    }
}

// MARK: - Category Breakdown Chart
struct CategoryBreakdownChart: View {
    let categories: [UsageReportStore.CategoryItem]
    
    var body: some View {
        VStack(spacing: 12) {
            ForEach(categories) { category in
                HStack {
                    Circle()
                        .fill(category.color)
                        .frame(width: 10, height: 10)
                    
                    Text(category.name)
                        .font(.subheadline)
                    
                    Spacer()
                    
                    Text(category.duration)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Text(String(format: "%.0f%%", category.percentage))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(width: 40, alignment: .trailing)
                }
                
                GeometryReader { geometry in
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(.systemGray5))
                        .overlay(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(category.color)
                                .frame(width: geometry.size.width * category.percentage / 100)
                        }
                }
                .frame(height: 8)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
        )
    }
}

#Preview {
    NavigationView {
        UsageReportView()
    }
}
