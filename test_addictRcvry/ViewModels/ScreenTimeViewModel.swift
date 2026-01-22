import Foundation
import SwiftUI

@MainActor
class ScreenTimeViewModel: ObservableObject {
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    // Today's stats
    @Published var todayStats: TodayStats?
    
    // Weekly stats
    @Published var weeklyStats: WeeklyStats?
    
    // Overall stats
    @Published var overallStats: OverallStats?
    
    private let apiService = APIService.shared
    
    // MARK: - Fetch Data
    
    func fetchTodayStats() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response = try await apiService.getTodayStats()
            if response.success {
                todayStats = response.data
            } else {
                errorMessage = "Failed to fetch today's stats"
            }
        } catch let error as APIError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = "An unexpected error occurred"
        }
        
        isLoading = false
    }
    
    func fetchWeeklyStats() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response = try await apiService.getWeeklyStats()
            if response.success {
                weeklyStats = response.data
            } else {
                errorMessage = "Failed to fetch weekly stats"
            }
        } catch let error as APIError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = "An unexpected error occurred"
        }
        
        isLoading = false
    }
    
    func fetchOverallStats() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response = try await apiService.getOverallStats()
            if response.success {
                overallStats = response.data
            } else {
                errorMessage = "Failed to fetch overall stats"
            }
        } catch let error as APIError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = "An unexpected error occurred"
        }
        
        isLoading = false
    }
    
    func fetchAllStats() async {
        isLoading = true
        errorMessage = nil
        
        async let today = apiService.getTodayStats()
        async let weekly = apiService.getWeeklyStats()
        async let overall = apiService.getOverallStats()
        
        do {
            let (todayResponse, weeklyResponse, overallResponse) = try await (today, weekly, overall)
            
            if todayResponse.success {
                todayStats = todayResponse.data
            }
            if weeklyResponse.success {
                weeklyStats = weeklyResponse.data
            }
            if overallResponse.success {
                overallStats = overallResponse.data
            }
        } catch let error as APIError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = "An unexpected error occurred"
        }
        
        isLoading = false
    }
    
    // MARK: - Refresh
    
    func refresh() async {
        await fetchAllStats()
    }
    
    // MARK: - Helpers
    
    func clearError() {
        errorMessage = nil
    }
}
