import SwiftUI

struct TimerView: View {
    @ObservedObject var screenTimeService: ScreenTimeService
    
    @State private var appName = ""
    @State private var selectedCategory: AppCategory = .other
    @State private var showingError = false
    @State private var errorMessage = ""
    
    var body: some View {
        NavigationView {
            VStack(spacing: 30) {
                Spacer()
                
                // Timer Display
                TimerDisplay(screenTimeService: screenTimeService)
                
                // App Info (when tracking)
                if screenTimeService.isTracking, let session = screenTimeService.currentSession {
                    VStack(spacing: 8) {
                        Text(session.appName)
                            .font(.title2)
                            .fontWeight(.semibold)
                        
                        HStack {
                            Image(systemName: session.category.icon)
                            Text(session.category.rawValue)
                        }
                        .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                // Controls
                if screenTimeService.isTracking {
                    // Stop Button
                    HStack(spacing: 20) {
                        Button(action: cancelTracking) {
                            VStack(spacing: 8) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 50))
                                    .foregroundColor(.gray)
                                Text("Cancel")
                                    .font(.caption)
                                    .foregroundColor(.gray)
                            }
                        }
                        
                        Button(action: stopTracking) {
                            VStack(spacing: 8) {
                                Image(systemName: "stop.circle.fill")
                                    .font(.system(size: 70))
                                    .foregroundColor(.red)
                                Text("Stop & Save")
                                    .font(.caption)
                                    .foregroundColor(.red)
                            }
                        }
                    }
                } else {
                    // Setup Form
                    VStack(spacing: 16) {
                        TextField("App Name", text: $appName)
                            .textFieldStyle(RoundedTextFieldStyle())
                            .padding(.horizontal)
                        
                        // Category Picker
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(AppCategory.allCases, id: \.self) { category in
                                    CategoryButton(
                                        category: category,
                                        isSelected: selectedCategory == category
                                    ) {
                                        selectedCategory = category
                                    }
                                }
                            }
                            .padding(.horizontal)
                        }
                        
                        // Start Button
                        Button(action: startTracking) {
                            HStack {
                                Image(systemName: "play.fill")
                                Text("Start Tracking")
                                    .fontWeight(.semibold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(appName.isEmpty ? Color.gray : Color.green)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                        }
                        .disabled(appName.isEmpty)
                        .padding(.horizontal)
                    }
                }
                
                Spacer()
            }
            .navigationTitle("Timer")
            .alert("Error", isPresented: $showingError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }
    
    private func startTracking() {
        screenTimeService.startTracking(appName: appName, category: selectedCategory)
    }
    
    private func stopTracking() {
        Task {
            do {
                try await screenTimeService.stopTracking()
                appName = ""
            } catch {
                errorMessage = error.localizedDescription
                showingError = true
            }
        }
    }
    
    private func cancelTracking() {
        screenTimeService.cancelTracking()
    }
}

// MARK: - Timer Display
struct TimerDisplay: View {
    @ObservedObject var screenTimeService: ScreenTimeService
    
    var displayTime: String {
        if let session = screenTimeService.currentSession {
            return formatTimerDisplay(session.elapsedSeconds)
        }
        return "00:00:00"
    }
    
    var body: some View {
        ZStack {
            // Background Circle
            Circle()
                .stroke(Color.gray.opacity(0.2), lineWidth: 12)
                .frame(width: 250, height: 250)
            
            // Progress Circle (when tracking)
            if screenTimeService.isTracking {
                Circle()
                    .trim(from: 0, to: progressValue)
                    .stroke(
                        Color.green,
                        style: StrokeStyle(lineWidth: 12, lineCap: .round)
                    )
                    .frame(width: 250, height: 250)
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: progressValue)
            }
            
            // Time Display
            VStack(spacing: 8) {
                Text(displayTime)
                    .font(.system(size: 48, weight: .bold, design: .monospaced))
                
                if screenTimeService.isTracking {
                    HStack {
                        Circle()
                            .fill(.green)
                            .frame(width: 8, height: 8)
                        Text("Recording")
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                } else {
                    Text("Ready to track")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
    
    // Progress for the circle (resets every minute)
    private var progressValue: CGFloat {
        guard let session = screenTimeService.currentSession else { return 0 }
        let secondsInMinute = session.elapsedSeconds % 60
        return CGFloat(secondsInMinute) / 60.0
    }
}

// MARK: - Category Button
struct CategoryButton: View {
    let category: AppCategory
    let isSelected: Bool
    let action: () -> Void
    
    var categoryColor: Color {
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
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: category.icon)
                    .font(.title3)
                Text(category.rawValue)
                    .font(.caption2)
            }
            .frame(width: 70, height: 60)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isSelected ? categoryColor.opacity(0.2) : Color.gray.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isSelected ? categoryColor : Color.clear, lineWidth: 2)
            )
        }
        .foregroundColor(isSelected ? categoryColor : .primary)
    }
}

// MARK: - Helper Functions
func formatTimerDisplay(_ seconds: Int) -> String {
    let hours = seconds / 3600
    let minutes = (seconds % 3600) / 60
    let secs = seconds % 60
    return String(format: "%02d:%02d:%02d", hours, minutes, secs)
}

#Preview {
    TimerView(screenTimeService: ScreenTimeService.shared)
}
