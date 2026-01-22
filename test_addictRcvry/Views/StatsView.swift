import SwiftUI
import Charts

struct StatsView: View {
    @ObservedObject var viewModel: ScreenTimeViewModel
    @State private var selectedTimeRange: TimeRange = .week
    
    enum TimeRange: String, CaseIterable {
        case week = "Week"
        case month = "Month"
        case all = "All Time"
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Time Range Picker
                    Picker("Time Range", selection: $selectedTimeRange) {
                        ForEach(TimeRange.allCases, id: \.self) { range in
                            Text(range.rawValue).tag(range)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    
                    // Weekly Chart
                    if let weeklyStats = viewModel.weeklyStats {
                        WeeklyChartCard(stats: weeklyStats)
                    }
                    
                    // Summary Stats
                    if let overallStats = viewModel.overallStats {
                        OverallStatsCard(stats: overallStats)
                    }
                    
                    // Top Apps This Week
                    if let topApps = viewModel.weeklyStats?.topApps, !topApps.isEmpty {
                        TopAppsCard(apps: topApps)
                    }
                }
                .padding()
            }
            .navigationTitle("Statistics")
            .refreshable {
                await viewModel.fetchAllStats()
            }
            .onAppear {
                Task {
                    await viewModel.fetchAllStats()
                }
            }
        }
    }
}

// MARK: - Weekly Chart Card
struct WeeklyChartCard: View {
    let stats: WeeklyStats
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("This Week")
                    .font(.headline)
                Spacer()
                Text(stats.formattedTotalDuration)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            // Bar Chart
            Chart {
                ForEach(stats.dailyStats) { day in
                    BarMark(
                        x: .value("Day", day.dayName),
                        y: .value("Duration", Double(day.duration) / 3600)
                    )
                    .foregroundStyle(Color.blue.gradient)
                    .cornerRadius(4)
                }
            }
            .frame(height: 200)
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisValueLabel {
                        if let hours = value.as(Double.self) {
                            Text("\(Int(hours))h")
                                .font(.caption2)
                        }
                    }
                }
            }
            
            // Average
            HStack {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .foregroundColor(.blue)
                Text("Daily Average: \(stats.formattedAverageDuration)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.gray.opacity(0.05))
        )
    }
}

// MARK: - Overall Stats Card
struct OverallStatsCard: View {
    let stats: OverallStats
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Overview")
                .font(.headline)
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 16) {
                StatBox(
                    title: "Total Time",
                    value: stats.formattedTotalDuration,
                    icon: "clock.fill",
                    color: .blue
                )
                
                StatBox(
                    title: "Daily Avg",
                    value: stats.formattedAverageDuration,
                    icon: "chart.bar.fill",
                    color: .green
                )
                
                StatBox(
                    title: "Sessions",
                    value: "\(stats.recordCount)",
                    icon: "list.bullet",
                    color: .orange
                )
                
                StatBox(
                    title: "Apps Used",
                    value: "\(stats.uniqueApps)",
                    icon: "app.fill",
                    color: .purple
                )
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.gray.opacity(0.05))
        )
    }
}

struct StatBox: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(color)
                Spacer()
            }
            
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(color.opacity(0.1))
        )
    }
}

// MARK: - Top Apps Card
struct TopAppsCard: View {
    let apps: [TopApp]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Top Apps This Week")
                .font(.headline)
            
            // Horizontal Bar Chart
            Chart {
                ForEach(apps) { app in
                    BarMark(
                        x: .value("Duration", Double(app.duration) / 60),
                        y: .value("App", app.appName)
                    )
                    .foregroundStyle(colorForCategory(app.category).gradient)
                    .cornerRadius(4)
                    .annotation(position: .trailing) {
                        Text(app.formattedDuration)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .frame(height: CGFloat(apps.count) * 50)
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel {
                        if let mins = value.as(Double.self) {
                            Text("\(Int(mins))m")
                                .font(.caption2)
                        }
                    }
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.gray.opacity(0.05))
        )
    }
    
    private func colorForCategory(_ category: String) -> Color {
        guard let appCategory = AppCategory(rawValue: category) else {
            return .secondary
        }
        
        switch appCategory.color {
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
}

// MARK: - Settings View
struct SettingsView: View {
    @ObservedObject var authViewModel: AuthViewModel
    
    var body: some View {
        NavigationView {
            List {
                // User Section
                Section {
                    if let user = authViewModel.currentUser {
                        HStack {
                            Image(systemName: "person.circle.fill")
                                .font(.system(size: 50))
                                .foregroundColor(.blue)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text(user.username)
                                    .font(.headline)
                                Text(user.email)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.vertical, 8)
                    }
                }
                
                // App Info Section
                Section("App Info") {
                    HStack {
                        Label("Version", systemImage: "info.circle")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        Label("Server Status", systemImage: "server.rack")
                        Spacer()
                        HStack {
                            Circle()
                                .fill(.green)
                                .frame(width: 8, height: 8)
                            Text("Connected")
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                // Data Section
                Section("Data") {
                    Button(action: {
                        // Export data action
                    }) {
                        Label("Export Data", systemImage: "square.and.arrow.up")
                    }
                    
                    Button(role: .destructive, action: {
                        // Clear local data action
                    }) {
                        Label("Clear Local Data", systemImage: "trash")
                    }
                }
                
                // Account Section
                Section {
                    Button(role: .destructive, action: {
                        authViewModel.logout()
                    }) {
                        HStack {
                            Spacer()
                            Text("Logout")
                                .fontWeight(.semibold)
                            Spacer()
                        }
                    }
                }
            }
            .navigationTitle("Settings")
        }
    }
}

#Preview("Stats View") {
    StatsView(viewModel: ScreenTimeViewModel())
}

#Preview("Settings View") {
    SettingsView(authViewModel: AuthViewModel())
}
