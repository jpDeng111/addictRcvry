import Foundation

// MARK: - User Model
struct User: Codable, Identifiable {
    let id: String
    let email: String
    let username: String
    let createdAt: String?
    let updatedAt: String?
    
    enum CodingKeys: String, CodingKey {
        case id
        case email
        case username
        case createdAt
        case updatedAt
    }
}

// MARK: - Auth Response
struct AuthResponse: Codable {
    let success: Bool
    let message: String
    let data: AuthData?
}

struct AuthData: Codable {
    let user: User
    let token: String
}

// MARK: - Login Request
struct LoginRequest: Codable {
    let email: String
    let password: String
}

// MARK: - Register Request
struct RegisterRequest: Codable {
    let email: String
    let password: String
    let username: String
}

// MARK: - Profile Response
struct ProfileResponse: Codable {
    let success: Bool
    let data: ProfileData?
}

struct ProfileData: Codable {
    let user: User
}

// MARK: - API Error Response
struct APIErrorResponse: Codable {
    let success: Bool
    let message: String
}
