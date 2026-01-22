import Foundation
import SwiftUI

@MainActor
class AuthViewModel: ObservableObject {
    @Published var isLoggedIn = false
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var currentUser: User?
    
    // Login form
    @Published var loginEmail = ""
    @Published var loginPassword = ""
    
    // Register form
    @Published var registerEmail = ""
    @Published var registerPassword = ""
    @Published var registerUsername = ""
    @Published var confirmPassword = ""
    
    private let apiService = APIService.shared
    
    init() {
        checkLoginStatus()
    }
    
    func checkLoginStatus() {
        isLoggedIn = apiService.isLoggedIn
        currentUser = apiService.getCurrentUser()
    }
    
    // MARK: - Login
    
    func login() async {
        guard !loginEmail.isEmpty, !loginPassword.isEmpty else {
            errorMessage = "Please fill in all fields"
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        do {
            let response = try await apiService.login(email: loginEmail, password: loginPassword)
            
            if response.success, let data = response.data {
                currentUser = data.user
                isLoggedIn = true
                clearForms()
            } else {
                errorMessage = response.message
            }
        } catch let error as APIError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = "An unexpected error occurred"
        }
        
        isLoading = false
    }
    
    // MARK: - Register
    
    func register() async {
        // Validation
        guard !registerEmail.isEmpty, !registerPassword.isEmpty, !registerUsername.isEmpty else {
            errorMessage = "Please fill in all fields"
            return
        }
        
        guard registerPassword == confirmPassword else {
            errorMessage = "Passwords do not match"
            return
        }
        
        guard registerPassword.count >= 6 else {
            errorMessage = "Password must be at least 6 characters"
            return
        }
        
        guard registerEmail.contains("@") else {
            errorMessage = "Please enter a valid email"
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        do {
            let response = try await apiService.register(
                email: registerEmail,
                password: registerPassword,
                username: registerUsername
            )
            
            if response.success, let data = response.data {
                currentUser = data.user
                isLoggedIn = true
                clearForms()
            } else {
                errorMessage = response.message
            }
        } catch let error as APIError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = "An unexpected error occurred"
        }
        
        isLoading = false
    }
    
    // MARK: - Logout
    
    func logout() {
        apiService.logout()
        isLoggedIn = false
        currentUser = nil
        clearForms()
    }
    
    // MARK: - Helpers
    
    private func clearForms() {
        loginEmail = ""
        loginPassword = ""
        registerEmail = ""
        registerPassword = ""
        registerUsername = ""
        confirmPassword = ""
    }
    
    func clearError() {
        errorMessage = nil
    }
}
