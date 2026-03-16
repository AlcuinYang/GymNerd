import SwiftUI

struct Phase4View: View {
    @ObservedObject var viewModel: OnboardingViewModel
    @State private var input = ""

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

            HStack(spacing: 12) {
                TextField("补充一点你希望 AI 知道的事", text: $input, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1...4)
                Button {
                    let message = input.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard message.isEmpty == false else { return }
                    input = ""
                    viewModel.sendPhase4Message(message)
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(Color.brandPrimary)
                }
                .disabled(viewModel.isPhase4Streaming)
            }
            .padding(20)
            .background(.ultraThinMaterial)
        }
        .task {
            await viewModel.startPhase4IfNeeded()
        }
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
