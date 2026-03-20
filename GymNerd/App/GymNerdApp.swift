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
    @State private var isBootstrappingProfile = false
    @State private var bootstrapErrorMessage: String?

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
                    bootstrapView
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
        .task(id: profiles.count) {
            await bootstrapProfileIfNeeded()
        }
    }

    private var bootstrapView: some View {
        VStack(spacing: .spacingMD) {
            if isBootstrappingProfile {
                SwiftUI.ProgressView()
                    .controlSize(.large)
                Text("正在初始化 GymNerd…")
                    .foregroundStyle(Color.textSecondary)
            } else if let errorMessage = bootstrapErrorMessage {
                Text("启动失败")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Color.textPrimary)
                Text(errorMessage)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color.textSecondary)
                Button("重试") {
                    bootstrapErrorMessage = nil
                    Task { await bootstrapProfileIfNeeded(force: true) }
                }
                .buttonStyle(.borderedProminent)
            } else {
                SwiftUI.ProgressView()
                    .controlSize(.large)
                Text("准备进入引导…")
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.backgroundPrimary.ignoresSafeArea())
    }

    private func bootstrapProfileIfNeeded(force: Bool = false) async {
        guard force || profiles.isEmpty else { return }
        guard isBootstrappingProfile == false else { return }

        isBootstrappingProfile = true
        defer { isBootstrappingProfile = false }

        do {
            let descriptor = FetchDescriptor<UserProfile>()
            if try modelContext.fetchCount(descriptor) > 0 {
                bootstrapErrorMessage = nil
                return
            }

            let profile = UserProfile()
            modelContext.insert(profile)
            try modelContext.save()
            bootstrapErrorMessage = nil
        } catch {
            bootstrapErrorMessage = error.localizedDescription
            appContainer.present(error: .invalidResponse("初始化用户资料失败：\(error.localizedDescription)"))
        }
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
            Color.clear
                .frame(height: AppTheme.floatingTabBarReservedInset)
        }
        .overlay(alignment: .bottom) {
            FloatingTabBar(selectedTab: $appContainer.selectedTab)
        }
        .ignoresSafeArea(.keyboard)
    }
}

private struct FloatingTabBar: View {
    @Binding var selectedTab: AppTab
    @Namespace private var selectionNamespace

    var body: some View {
        HStack(spacing: 6) {
            ForEach(TabBarItem.allCases) { item in
                FloatingTabBarButton(
                    item: item,
                    isSelected: selectedTab == item.tab,
                    selectionNamespace: selectionNamespace
                ) {
                    guard selectedTab != item.tab else { return }
                    AppTheme.hapticSelection()
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
                        selectedTab = item.tab
                    }
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.42),
                                    Color.white.opacity(0.08),
                                    Color.brandLight.opacity(0.18)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.85),
                                    Color.white.opacity(0.18)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.9
                        )
                }
                .overlay(alignment: .top) {
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.46),
                                    .clear
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .padding(.horizontal, 18)
                        .padding(.top, 1)
                        .frame(height: 24)
                }
        }
        .compositingGroup()
        .shadow(color: Color.black.opacity(0.10), radius: 28, x: 0, y: 12)
        .shadow(color: Color.brandPrimary.opacity(0.10), radius: 18, x: 0, y: 6)
        .padding(.horizontal, .spacingLG)
        .padding(.bottom, AppTheme.floatingTabBarBottomPadding)
    }
}

private struct FloatingTabBarButton: View {
    let item: TabBarItem
    let isSelected: Bool
    let selectionNamespace: Namespace.ID
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: item.systemImage)
                    .font(.system(size: item.iconSize, weight: isSelected ? .semibold : .medium))
                    .symbolRenderingMode(.hierarchical)

                Text(item.title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium, design: .rounded))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? Color.brandPrimary : Color.textSecondary)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background {
                if isSelected {
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.86),
                                    Color.brandLight.opacity(0.92),
                                    Color.white.opacity(0.72)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay {
                            Capsule(style: .continuous)
                                .strokeBorder(Color.white.opacity(0.88), lineWidth: 0.9)
                        }
                        .shadow(color: Color.white.opacity(0.22), radius: 10, x: 0, y: 1)
                        .shadow(color: Color.brandPrimary.opacity(0.16), radius: 16, x: 0, y: 6)
                        .matchedGeometryEffect(id: "floating-tab-selection", in: selectionNamespace)
                }
            }
            .contentShape(Rectangle())
            .scaleEffect(isSelected ? 1 : 0.97)
            .animation(.smooth(duration: 0.22), value: isSelected)
        }
        .buttonStyle(.plain)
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

    var iconSize: CGFloat {
        switch self {
        case .chat: 19
        case .settings: 18
        default: 17
        }
    }
}
