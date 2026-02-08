import Foundation

// MARK: - Screen Time Record Model
struct ScreenTimeRecord: Codable, Identifiable {
    let id: String
    let appName: String
    let bundleId: String?
    let category: String
    let duration: Int
    let formattedDuration: String?
    let startTime: String
    let endTime: String
    let date: String
    
    var percentage: Int?
}

// MARK: - Create Record Request
struct CreateRecordRequest: Codable {
    let appName: String
    let bundleId: String?
    let category: String
    let duration: Int
    let startTime: String
    let endTime: String
}

// MARK: - Today Stats Response
struct TodayStatsResponse: Codable {
    let success: Bool
    let data: TodayStats?
}

struct TodayStats: Codable {
    let date: String
    let totalDuration: Int
    let formattedTotalDuration: String
    let recordCount: Int
    let apps: [AppUsage]
    let categories: [CategoryUsage]
}

struct AppUsage: Codable, Identifiable {
    var id: String { appName }
    let appName: String
    let duration: Int
    let formattedDuration: String
    let category: String
    let percentage: Int
}

struct CategoryUsage: Codable, Identifiable {
    var id: String { category }
    let category: String
    let duration: Int
    let formattedDuration: String
    let percentage: Int
}

// MARK: - Weekly Stats Response
struct WeeklyStatsResponse: Codable {
    let success: Bool
    let data: WeeklyStats?
}

struct WeeklyStats: Codable {
    let startDate: String
    let endDate: String
    let totalDuration: Int
    let formattedTotalDuration: String
    let averageDailyDuration: Int
    let formattedAverageDuration: String
    let dailyStats: [DailyStat]
    let topApps: [TopApp]
}

struct DailyStat: Codable, Identifiable {
    var id: String { date }
    let date: String
    let dayName: String
    let duration: Int
    let formattedDuration: String
}

struct TopApp: Codable, Identifiable {
    var id: String { appName }
    let appName: String
    let duration: Int
    let formattedDuration: String
    let category: String
}

// MARK: - Overall Stats Response
struct OverallStatsResponse: Codable {
    let success: Bool
    let data: OverallStats?
}

struct OverallStats: Codable {
    let totalDuration: Int
    let formattedTotalDuration: String
    let recordCount: Int
    let uniqueDays: Int
    let uniqueApps: Int
    let averageDailyDuration: Int
    let formattedAverageDuration: String
}

// MARK: - Records Response
struct RecordsResponse: Codable {
    let success: Bool
    let data: RecordsData?
}

struct RecordsData: Codable {
    let records: [ScreenTimeRecord]
    let pagination: Pagination
}

struct Pagination: Codable {
    let page: Int
    let limit: Int
    let total: Int
    let totalPages: Int
}

// MARK: - Create Record Response
struct CreateRecordResponse: Codable {
    let success: Bool
    let message: String
    let data: CreateRecordData?
}

struct CreateRecordData: Codable {
    let record: ScreenTimeRecord
}

// MARK: - App Category Enum
enum AppCategory: String, CaseIterable, Codable {
    case social = "Social"
    case entertainment = "Entertainment"
    case productivity = "Productivity"
    case games = "Games"
    case education = "Education"
    case health = "Health"
    case shopping = "Shopping"
    case news = "News"
    case other = "Other"
    
    var icon: String {
        switch self {
        case .social: return "person.2.fill"
        case .entertainment: return "play.tv.fill"
        case .productivity: return "briefcase.fill"
        case .games: return "gamecontroller.fill"
        case .education: return "book.fill"
        case .health: return "heart.fill"
        case .shopping: return "cart.fill"
        case .news: return "newspaper.fill"
        case .other: return "app.fill"
        }
    }
    
    var color: String {
        switch self {
        case .social: return "blue"
        case .entertainment: return "purple"
        case .productivity: return "green"
        case .games: return "orange"
        case .education: return "cyan"
        case .health: return "red"
        case .shopping: return "pink"
        case .news: return "gray"
        case .other: return "secondary"
        }
    }
}

// MARK: - Sync Request/Response Models

struct SyncRequest: Codable {
    let dailySummaries: [SyncDailySummary]
}

struct SyncDailySummary: Codable {
    let date: String
    let appRecords: [SyncAppRecord]
}

struct SyncAppRecord: Codable {
    let bundleId: String
    let appName: String
    let category: String
    let totalSeconds: Int
    let sessions: [SyncSession]
}

struct SyncSession: Codable {
    let startTime: String
    let endTime: String
    let durationSeconds: Int
}

struct SyncResponse: Codable {
    let success: Bool
    let message: String
    let data: SyncResponseData?
}

struct SyncResponseData: Codable {
    let createdCount: Int
    let updatedCount: Int
    let errors: [String]?
}

struct ExportResponse: Codable {
    let success: Bool
    let data: ExportData?
}

struct ExportData: Codable {
    let exportedAt: String
    let recordCount: Int
    let dayCount: Int
    let dailySummaries: [ExportDailySummary]
}

struct ExportDailySummary: Codable {
    let date: String
    let totalSeconds: Int
    let appRecords: [ExportAppRecord]
}

struct ExportAppRecord: Codable {
    let appName: String
    let bundleId: String?
    let category: String
    let totalSeconds: Int
    let sessions: [ExportSession]
}

struct ExportSession: Codable {
    let startTime: String
    let endTime: String
    let durationSeconds: Int
}
