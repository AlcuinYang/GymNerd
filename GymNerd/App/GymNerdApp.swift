// GymNerd · App · 应用入口并注入依赖容器
import SwiftUI
import SwiftData

@main
struct GymNerdApp: App {
    @StateObject private var appContainer = AppContainer()

    var body: some Scene {
        WindowGroup {
            RootView()
                .id(appContainer.cloudSyncEnabled)
                .environmentObject(appContainer)
        }
        .modelContainer(appContainer.modelContainer)
    }
}

private struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appContainer: AppContainer
    @Query private var profiles: [UserProfile]

    var body: some View {
        ZStack(alignment: .top) {
            Group {
                if let profile = profiles.first {
                    if profile.onboardingCompleted {
                        MainTabView()
                    } else {
                        OnboardingView(profile: profile)
                    }
                } else {
                    SwiftUI.ProgressView()
                        .task {
                            guard profiles.isEmpty else { return }
                            let profile = UserProfile()
                            modelContext.insert(profile)
                            try? modelContext.save()
                        }
                }
            }

            if let banner = appContainer.activeBanner {
                GNErrorBanner(
                    error: banner.error,
                    onDismiss: { appContainer.dismissBanner(id: banner.id) },
                    onAction: {
                        if case .invalidAPIKey = banner.error {
                            appContainer.selectedTab = .settings
                        }
                        appContainer.dismissBanner(id: banner.id)
                    }
                )
                .padding(.horizontal, .spacingLG)
                .padding(.top, .spacingSM)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(1)
                .task(id: banner.id) {
                    try? await Task.sleep(for: .seconds(3))
                    appContainer.dismissBanner(id: banner.id)
                }
            }
        }
        .animation(.snappy(duration: 0.28), value: appContainer.activeBanner?.id)
    }
}

private struct MainTabView: View {
    @EnvironmentObject private var appContainer: AppContainer

    var body: some View {
        TabView(selection: $appContainer.selectedTab) {
            DashboardView()
                .tag(AppTab.today)
            PlanView()
                .tag(AppTab.plan)
            ChatView()
                .tag(AppTab.chat)
            ProgressView()
                .tag(AppTab.progress)
            SettingsView()
                .tag(AppTab.settings)
        }
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom) {
            mainTabBar
        }
    }

    private var mainTabBar: some View {
        HStack(spacing: .spacingSM) {
            ForEach(TabBarItem.allCases) { item in
                Button {
                    guard appContainer.selectedTab != item.tab else { return }
                    AppTheme.hapticSelection()
                    appContainer.selectedTab = item.tab
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: item.systemImage)
                            .font(.system(size: item.tab == .chat ? 21 : 18, weight: .semibold))
                            .foregroundStyle(appContainer.selectedTab == item.tab ? Color.brandPrimary : Color.textSecondary)
                            .frame(width: 36, height: 28)
                        Text(item.title)
                            .font(.system(size: 11, weight: appContainer.selectedTab == item.tab ? .semibold : .medium))
                            .foregroundStyle(appContainer.selectedTab == item.tab ? Color.brandPrimary : Color.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: .radiusLG, style: .continuous)
                            .fill(appContainer.selectedTab == item.tab ? Color.brandLight : .clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, .spacingMD)
        .padding(.top, .spacingSM)
        .padding(.bottom, .spacingSM)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Divider()
        }
    }
}

private enum TabBarItem: CaseIterable, Identifiable {
    case today
    case plan
    case chat
    case progress
    case settings

    var id: AppTab { tab }

    var tab: AppTab {
        switch self {
        case .today: .today
        case .plan: .plan
        case .chat: .chat
        case .progress: .progress
        case .settings: .settings
        }
    }

    var title: String {
        switch self {
        case .today: "今日"
        case .plan: "计划"
        case .chat: "对话"
        case .progress: "数据"
        case .settings: "我的"
        }
    }

    var systemImage: String {
        switch self {
        case .today: "sun.max.fill"
        case .plan: "calendar"
        case .chat: "bubble.left.and.bubble.right.fill"
        case .progress: "chart.line.uptrend.xyaxis"
        case .settings: "person.crop.circle"
        }
    }
}
