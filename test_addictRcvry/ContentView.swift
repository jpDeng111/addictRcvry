//
//  ContentView.swift
//  test_addictRcvry
//
//  Created by JosephJoestar(JOJO II) on 2026/1/22.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var authViewModel = AuthViewModel()
    @StateObject private var screenTimeViewModel = ScreenTimeViewModel()
    @StateObject private var screenTimeService = ScreenTimeService.shared
    
    var body: some View {
        Group {
            if authViewModel.isLoggedIn {
                MainTabView(
                    authViewModel: authViewModel,
                    screenTimeViewModel: screenTimeViewModel,
                    screenTimeService: screenTimeService
                )
            } else {
                LoginView(viewModel: authViewModel)
            }
        }
    }
}

// MARK: - Main Tab View
struct MainTabView: View {
    @ObservedObject var authViewModel: AuthViewModel
    @ObservedObject var screenTimeViewModel: ScreenTimeViewModel
    @ObservedObject var screenTimeService: ScreenTimeService
    
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView(
                viewModel: screenTimeViewModel,
                screenTimeService: screenTimeService,
                authViewModel: authViewModel
            )
            .tabItem {
                Label("Dashboard", systemImage: "house.fill")
            }
            .tag(0)
            
            TimerView(screenTimeService: screenTimeService)
                .tabItem {
                    Label("Timer", systemImage: "timer")
                }
                .tag(1)
            
            StatsView(viewModel: screenTimeViewModel)
                .tabItem {
                    Label("Stats", systemImage: "chart.bar.fill")
                }
                .tag(2)
            
            SettingsView(authViewModel: authViewModel)
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
                .tag(3)
        }
    }
}

#Preview {
    ContentView()
}
