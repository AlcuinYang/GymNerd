// GymNerd · Chat · 对话主界面
import SwiftUI
import SwiftData

struct ChatView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appContainer: AppContainer
    @StateObject private var viewModel = ChatViewModel()
    @FocusState private var isInputFocused: Bool
    @State private var keyboardHeight: CGFloat = 0
    @State private var safeAreaBottom: CGFloat = 0

    private var composerBottomOffset: CGFloat {
        AppTheme.floatingTabBarReservedInset - safeAreaBottom + .spacingSM
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                chatBackground
                    .contentShape(Rectangle())
                    .onTapGesture { isInputFocused = false }

                VStack(spacing: .spacingMD) {
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(spacing: .spacingLG) {
                                if viewModel.bubbles.isEmpty {
                                    WelcomeMenuView(items: viewModel.quickActions) { action in
                                        Task {
                                            await viewModel.apply(
                                                action: action.behavior,
                                                modelContext: modelContext,
                                                router: appContainer.llmRouter,
                                                appContainer: appContainer
                                            )
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                    .opacity(isInputFocused ? 0 : 1)
                                    .animation(.easeOut(duration: 0.18), value: isInputFocused)
                                } else {
                                    ForEach(viewModel.bubbles) { bubble in
                                        messageBubble(bubble)
                                            .id(bubble.id)
                                            .transition(.move(edge: .bottom).combined(with: .opacity))
                                    }

                                    ForEach(viewModel.actionCards) { card in
                                        ActionCardView(
                                            card: card,
                                            onUndo: { viewModel.undo(card: card, modelContext: modelContext) },
                                            onEdit: { viewModel.edit(card: card) }
                                        )
                                    }
                                }

                                Color.clear.frame(height: 220).id("bottom")
                            }
                            .padding(.horizontal, .spacingLG)
                            .padding(.top, .spacingSM)
                        }
                        .scrollDismissesKeyboard(.interactively)
                        .onChange(of: viewModel.bubbles.count) {
                            withAnimation(.snappy(duration: 0.28)) { proxy.scrollTo("bottom") }
                        }
                    }

                    composerDock
                }
                .safeAreaPadding(.top, .spacingSM)
            }
            .background(
                GeometryReader { geo in
                    Color.clear.onAppear { safeAreaBottom = geo.safeAreaInsets.bottom }
                }
            )
            .navigationTitle("对话")
            .toolbarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .task {
                await viewModel.refresh(modelContext: modelContext, router: appContainer.llmRouter)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { notification in
            guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            let newHeight = max(0, UIScreen.main.bounds.height - frame.minY)
            withAnimation(.easeOut(duration: 0.25)) { keyboardHeight = newHeight }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.25)) { keyboardHeight = 0 }
        }
    }

    private var composerDock: some View {
        VStack(spacing: 12) {
            if viewModel.bubbles.isEmpty == false {
                QuickActionBarView(actions: viewModel.quickActions) { action in
                    Task {
                        await viewModel.apply(
                            action: action.behavior,
                            modelContext: modelContext,
                            router: appContainer.llmRouter,
                            appContainer: appContainer
                        )
                    }
                }
                .padding(.horizontal, .spacingLG)
            }

            VStack(alignment: .leading, spacing: 14) {
                TextField(viewModel.bubbles.isEmpty ? "有问题尽管问 GymNerd AI" : "继续聊，或直接记录今天的饮食和训练", text: $viewModel.inputText, axis: .vertical)
                    .focused($isInputFocused)
                    .textFieldStyle(.plain)
                    .lineLimit(1...5)
                    .submitLabel(.send)
                    .onSubmit {
                        isInputFocused = false
                        Task {
                            await viewModel.send(
                                modelContext: modelContext,
                                router: appContainer.llmRouter,
                                appContainer: appContainer
                            )
                        }
                    }
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Color.textPrimary)

                HStack(spacing: 10) {
                    inputPill(systemImage: "bubble.left.and.bubble.right", title: "对话")
                    inputPill(systemImage: "sparkles", title: "AI 记录")
                    Spacer()
                    circleAction(symbol: "plus")
                    sendButton
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 18)
            .background(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.82), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 20, x: 0, y: 10)
            .overlay(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.68, green: 0.95, blue: 0.82, opacity: 0.22),
                                Color(red: 0.69, green: 0.86, blue: 0.99, opacity: 0.18),
                                Color(red: 0.98, green: 0.94, blue: 0.70, opacity: 0.16),
                                Color.clear
                            ],
                            startPoint: .bottomLeading,
                            endPoint: .topTrailing
                        )
                    )
                    .blendMode(.plusLighter)
                    .allowsHitTesting(false)
            }
            .padding(.horizontal, .spacingLG)
            .padding(
                .bottom,
                keyboardHeight > 0
                    ? max(.spacingLG, keyboardHeight - safeAreaBottom)
                    : composerBottomOffset
            )
            .animation(.easeOut(duration: 0.25), value: keyboardHeight)
        }
    }

    private var sendButton: some View {
        Button {
            isInputFocused = false
            Task {
                await viewModel.send(
                    modelContext: modelContext,
                    router: appContainer.llmRouter,
                    appContainer: appContainer
                )
            }
        } label: {
            Group {
                if viewModel.isSending {
                    SwiftUI.ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 17, weight: .bold))
                }
            }
            .foregroundStyle(.white)
            .frame(width: 46, height: 46)
            .background(
                LinearGradient(
                    colors: [Color.brandPrimary, Color.brandAccent],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(Circle())
            .shadow(color: Color.brandPrimary.opacity(0.3), radius: 10, x: 0, y: 5)
        }
        .disabled(viewModel.isSending)
        .opacity(viewModel.isSending ? 0.55 : 1)
    }

    private func inputPill(systemImage: String, title: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
            Text(title)
                .font(.system(size: 14, weight: .medium))
        }
        .foregroundStyle(Color.textPrimary)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.backgroundPrimary.opacity(0.86))
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .strokeBorder(Color.white.opacity(0.78), lineWidth: 1)
        )
    }

    private func circleAction(symbol: String) -> some View {
        Button {} label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.textPrimary)
                .frame(width: 42, height: 42)
                .background(Color.backgroundPrimary.opacity(0.86))
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .strokeBorder(Color.white.opacity(0.8), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private func messageBubble(_ bubble: ChatViewModel.Bubble) -> some View {
        HStack(alignment: .bottom, spacing: .spacingSM) {
            if bubble.role == .assistant {
                avatarBubble

                Group {
                    if bubble.text.isEmpty && viewModel.isSending {
                        GNLoadingDots()
                            .padding(.horizontal, .spacingLG)
                            .padding(.vertical, .spacingMD)
                    } else {
                        Text(bubble.text)
                            .padding(.horizontal, .spacingLG)
                            .padding(.vertical, .spacingMD)
                    }
                }
                .background(Color.backgroundPrimary.opacity(0.94))
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 22,
                        bottomLeadingRadius: 10,
                        bottomTrailingRadius: 22,
                        topTrailingRadius: 22,
                        style: .continuous
                    )
                )
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 22,
                        bottomLeadingRadius: 10,
                        bottomTrailingRadius: 22,
                        topTrailingRadius: 22,
                        style: .continuous
                    )
                    .strokeBorder(Color.white.opacity(0.8), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.04), radius: 10, x: 0, y: 4)

                Spacer(minLength: 28)
            } else {
                Spacer(minLength: 28)

                Text(bubble.text)
                    .padding(.horizontal, .spacingLG)
                    .padding(.vertical, .spacingMD)
                    .foregroundStyle(.white)
                    .background(
                        LinearGradient(
                            colors: [Color.brandPrimary, Color.brandAccent],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 22,
                            bottomLeadingRadius: 22,
                            bottomTrailingRadius: 10,
                            topTrailingRadius: 22,
                            style: .continuous
                        )
                    )
                    .shadow(color: Color.brandPrimary.opacity(0.18), radius: 10, x: 0, y: 5)
            }
        }
    }

    private var chatBackground: some View {
        ZStack {
            LinearGradient(
                colors: [Color.brandLight.opacity(0.42), Color.backgroundSecondary, Color.backgroundPrimary],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.70, green: 0.95, blue: 0.83, opacity: 0.42),
                            Color(red: 0.73, green: 0.89, blue: 0.99, opacity: 0.30),
                            Color(red: 0.99, green: 0.95, blue: 0.70, opacity: 0.24),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 18,
                        endRadius: 250
                    )
                )
                .frame(width: 420, height: 420)
                .blur(radius: 24)
                .offset(y: 220)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.81, green: 0.95, blue: 0.82, opacity: 0.22),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 4,
                        endRadius: 180
                    )
                )
                .frame(width: 260, height: 260)
                .blur(radius: 18)
                .offset(x: -90, y: 120)
        }
    }

    private var avatarBubble: some View {
        ZStack {
            Circle()
                .fill(Color.brandLight)
            Image(systemName: "sparkles")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.brandPrimary)
        }
        .frame(width: 30, height: 30)
    }
}
