import SwiftUI

struct Phase4View: View {
    @ObservedObject var viewModel: OnboardingViewModel
    @State private var input = ""
    @State private var keyboardHeight: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("直接生成计划") {
                    viewModel.finishPhase4()
                }
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .contentShape(Rectangle())
            .onTapGesture { dismissKeyboard() }

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 14) {
                        ForEach(Array(viewModel.phase4Messages.enumerated()), id: \.offset) { index, message in
                            bubble(message)
                                .id(index)
                        }

                        if viewModel.isPhase4Streaming {
                            HStack {
                                DotTypingView()
                                Spacer()
                            }
                        }
                    }
                    .padding(24)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: viewModel.phase4Messages.count) { _, _ in
                    withAnimation {
                        proxy.scrollTo(viewModel.phase4Messages.count - 1, anchor: .bottom)
                    }
                }
            }

            if viewModel.phase4Done {
                Button("继续") {
                    viewModel.advance()
                }
                .onboardingPrimaryButton()
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            HStack(spacing: .spacingMD) {
                TextField("随便说...", text: $input, axis: .vertical)
                    .lineLimit(1...5)
                    .font(.body)
                    .foregroundStyle(.primary)
                Button {
                    send()
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(trimmedInput.isEmpty ? AnyShapeStyle(.tertiary) : AnyShapeStyle(Color.brandPrimary))
                }
                .disabled(trimmedInput.isEmpty || viewModel.isPhase4Streaming)
            }
            .padding(.horizontal, .spacingLG)
            .padding(.vertical, .spacingMD)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: .radiusFull, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: .radiusFull, style: .continuous)
                    .strokeBorder(.white.opacity(0.25), lineWidth: 1)
            )
            .padding(.horizontal, .spacingLG)
            .padding(.top, .spacingLG)
            .padding(.bottom, keyboardHeight > 0 ? keyboardHeight : .spacingLG)
            .animation(.easeOut(duration: 0.25), value: keyboardHeight)
        }
        .contentShape(Rectangle())
        .onTapGesture { dismissKeyboard() }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { notification in
            guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            let newHeight = max(0, UIScreen.main.bounds.height - frame.minY)
            withAnimation(.easeOut(duration: 0.25)) { keyboardHeight = newHeight }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.25)) { keyboardHeight = 0 }
        }
        .task {
            await viewModel.startPhase4IfNeeded()
        }
    }

    private var trimmedInput: String {
        input.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func bubble(_ message: ChatMessage) -> some View {
        HStack {
            if message.role == .assistant {
                Text(message.content)
                    .padding(16)
                    .background(Color.white)
                    .foregroundStyle(Color.brandPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                Spacer()
            } else {
                Spacer()
                Text(message.content)
                    .padding(16)
                    .background(Color.brandPrimary)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
    }

    private func send() {
        guard trimmedInput.isEmpty == false, viewModel.isPhase4Streaming == false else { return }
        let message = trimmedInput
        input = ""
        viewModel.sendPhase4Message(message)
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

private struct DotTypingView: View {
    @State private var animate = false

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(Color.brandAccent.opacity(0.8))
                    .frame(width: 8, height: 8)
                    .offset(y: animate ? -4 : 4)
                    .animation(
                        .easeInOut(duration: 0.5)
                        .repeatForever()
                        .delay(Double(index) * 0.12),
                        value: animate
                    )
            }
        }
        .padding(16)
        .background(.white)
        .clipShape(Capsule())
        .onAppear { animate = true }
    }
}
