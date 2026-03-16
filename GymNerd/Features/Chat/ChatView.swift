// GymNerd · Chat · 对话主界面
import SwiftUI
import SwiftData

struct ChatView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appContainer: AppContainer
    @StateObject private var viewModel = ChatViewModel()
    @FocusState private var isInputFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: .spacingMD) {
                if let nudge = viewModel.nudges.first {
                    NudgeCardView(nudge: nudge) {
                        Task {
                            await viewModel.apply(
                                action: nudge.primaryActionBehavior,
                                modelContext: modelContext,
                                router: appContainer.llmRouter,
                                appContainer: appContainer
                            )
                        }
                    }
                }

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
                            } else {
                                ForEach(viewModel.bubbles) { bubble in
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
                                            .background(Color.backgroundPrimary.opacity(0.96))
                                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                                    .strokeBorder(Color.white.opacity(0.72), lineWidth: 1)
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
                                                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                        }
                                    }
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

                            Color.clear.frame(height: 1).id("bottom")
                        }
                        .padding(.horizontal, .spacingLG)
                        .padding(.top, .spacingSM)
                    }
                    .onChange(of: viewModel.bubbles.count) {
                        withAnimation(.snappy(duration: 0.28)) { proxy.scrollTo("bottom") }
                    }
                }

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

                HStack(spacing: .spacingSM) {
                    VStack(alignment: .leading, spacing: 6) {
                        TextField("例如：我中午吃了鸡胸肉沙拉", text: $viewModel.inputText, axis: .vertical)
                            .focused($isInputFocused)
                            .textFieldStyle(.plain)
                            .lineLimit(1...4)

                        Text(isInputFocused ? "支持自然语言记录饮食、训练、体重和饮水" : "说一句就能记下来")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.textSecondary)
                    }

                    Button {
                        Task {
                            await viewModel.send(
                                modelContext: modelContext,
                                router: appContainer.llmRouter,
                                appContainer: appContainer
                            )
                        }
                    } label: {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 16, weight: .semibold))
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
                    }
                    .disabled(viewModel.isSending)
                    .opacity(viewModel.isSending ? 0.55 : 1)
                }
                .padding(.horizontal, .spacingLG)
                .padding(.vertical, .spacingMD)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: .radiusXL, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: .radiusXL, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.75), lineWidth: 1)
                )
                .padding(.horizontal, .spacingLG)
                .padding(.bottom, .spacingLG)
            }
            .background(
                LinearGradient(
                    colors: [Color.brandLight.opacity(0.75), Color.backgroundSecondary, Color.backgroundPrimary],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .navigationTitle("对话")
            .task {
                await viewModel.refresh(modelContext: modelContext)
            }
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
