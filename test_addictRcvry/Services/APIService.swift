import Foundation

// MARK: - API Error
enum APIError: LocalizedError {
    case invalidURL
    case noData
    case decodingError
    case serverError(String)
    case unauthorized
    case networkError(Error)
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .noData:
            return "No data received"
        case .decodingError:
            return "Failed to decode response"
        case .serverError(let message):
            return message
        case .unauthorized:
            return "Please login again"
        case .networkError(let error):
            return error.localizedDescription
        }
    }
}

// MARK: - API Service
class APIService {
    static let shared = APIService()
    
    // Change this to your server URL
    // For simulator: http://localhost:3000
    // For real device: use your Mac's IP address, e.g., http://192.168.1.100:3000
    private let baseURL = "http://localhost:3000/api"
    
    private var token: String? {
        get { UserDefaults.standard.string(forKey: "authToken") }
        set { UserDefaults.standard.set(newValue, forKey: "authToken") }
    }
    
    private init() {}
    
    // MARK: - Auth Endpoints
    
    func register(email: String, password: String, username: String) async throws -> AuthResponse {
        let request = RegisterRequest(email: email, password: password, username: username)
        let response: AuthResponse = try await post("/auth/register", body: request)
        
        if response.success, let data = response.data {
            token = data.token
            saveUser(data.user)
        }
        
        return response
    }
    
    func login(email: String, password: String) async throws -> AuthResponse {
        let request = LoginRequest(email: email, password: password)
        let response: AuthResponse = try await post("/auth/login", body: request)
        
        if response.success, let data = response.data {
            token = data.token
            saveUser(data.user)
        }
        
        return response
    }
    
    func getProfile() async throws -> ProfileResponse {
        return try await get("/auth/profile", authenticated: true)
    }
    
    func logout() {
        token = nil
        UserDefaults.standard.removeObject(forKey: "currentUser")
    }
    
    var isLoggedIn: Bool {
        return token != nil
    }
    
    // MARK: - Screen Time Endpoints
    
    func createRecord(appName: String, bundleId: String?, category: String, duration: Int, startTime: Date, endTime: Date) async throws -> CreateRecordResponse {
        let formatter = ISO8601DateFormatter()
        let request = CreateRecordRequest(
            appName: appName,
            bundleId: bundleId,
            category: category,
            duration: duration,
            startTime: formatter.string(from: startTime),
            endTime: formatter.string(from: endTime)
        )
        return try await post("/screentime/record", body: request, authenticated: true)
    }
    
    func getTodayStats() async throws -> TodayStatsResponse {
        return try await get("/screentime/today", authenticated: true)
    }
    
    func getWeeklyStats() async throws -> WeeklyStatsResponse {
        return try await get("/screentime/weekly", authenticated: true)
    }
    
    func getOverallStats(startDate: String? = nil, endDate: String? = nil) async throws -> OverallStatsResponse {
        var path = "/screentime/stats"
        var queryItems: [String] = []
        
        if let start = startDate {
            queryItems.append("startDate=\(start)")
        }
        if let end = endDate {
            queryItems.append("endDate=\(end)")
        }
        
        if !queryItems.isEmpty {
            path += "?" + queryItems.joined(separator: "&")
        }
        
        return try await get(path, authenticated: true)
    }
    
    func getRecords(date: String? = nil, page: Int = 1, limit: Int = 20) async throws -> RecordsResponse {
        var path = "/screentime/records?page=\(page)&limit=\(limit)"
        if let date = date {
            path += "&date=\(date)"
        }
        return try await get(path, authenticated: true)
    }
    
    // MARK: - Sync Endpoints
    
    func syncDailySummaries(_ summaries: [DailyUsageSummary]) async throws -> SyncResponse {
        let request = SyncRequest(dailySummaries: summaries.map { summary in
            SyncDailySummary(
                date: summary.date,
                appRecords: summary.appRecords.map { record in
                    SyncAppRecord(
                        bundleId: record.bundleId,
                        appName: record.appName,
                        category: record.category,
                        totalSeconds: record.totalSeconds,
                        sessions: record.sessions.map { session in
                            SyncSession(
                                startTime: ISO8601DateFormatter().string(from: session.startTime),
                                endTime: ISO8601DateFormatter().string(from: session.endTime),
                                durationSeconds: session.durationSeconds
                            )
                        }
                    )
                }
            )
        })
        return try await post("/screentime/sync", body: request, authenticated: true)
    }
    
    func exportData() async throws -> ExportResponse {
        return try await get("/screentime/export", authenticated: true)
    }
    
    // MARK: - Helper Methods
    
    private func get<T: Decodable>(_ path: String, authenticated: Bool = false) async throws -> T {
        guard let url = URL(string: baseURL + path) else {
            throw APIError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        if authenticated, let token = token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        return try await performRequest(request)
    }
    
    private func post<T: Decodable, B: Encodable>(_ path: String, body: B, authenticated: Bool = false) async throws -> T {
        guard let url = URL(string: baseURL + path) else {
            throw APIError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        if authenticated, let token = token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        let encoder = JSONEncoder()
        request.httpBody = try encoder.encode(body)
        
        return try await performRequest(request)
    }
    
    private func performRequest<T: Decodable>(_ request: URLRequest) async throws -> T {
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.noData
            }
            
            // Check for unauthorized
            if httpResponse.statusCode == 401 {
                logout()
                throw APIError.unauthorized
            }
            
            // Try to decode error response first
            if httpResponse.statusCode >= 400 {
                if let errorResponse = try? JSONDecoder().decode(APIErrorResponse.self, from: data) {
                    throw APIError.serverError(errorResponse.message)
                }
                throw APIError.serverError("Server error: \(httpResponse.statusCode)")
            }
            
            let decoder = JSONDecoder()
            return try decoder.decode(T.self, from: data)
        } catch let error as APIError {
            throw error
        } catch let error as DecodingError {
            print("Decoding error: \(error)")
            throw APIError.decodingError
        } catch {
            throw APIError.networkError(error)
        }
    }
    
    // MARK: - User Storage
    
    private func saveUser(_ user: User) {
        if let encoded = try? JSONEncoder().encode(user) {
            UserDefaults.standard.set(encoded, forKey: "currentUser")
        }
    }
    
    func getCurrentUser() -> User? {
        guard let data = UserDefaults.standard.data(forKey: "currentUser"),
              let user = try? JSONDecoder().decode(User.self, from: data) else {
            return nil
        }
        return user
    }
}
