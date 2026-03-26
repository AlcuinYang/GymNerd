import SwiftUI
import SwiftData

struct OnboardingView: View {
    @EnvironmentObject private var appContainer: AppContainer
    @Environment(\.modelContext) private var modelContext
    @Bindable var profile: UserProfile

    @StateObject private var viewModel = OnboardingViewModel()

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                colors: [Color.brandLight.opacity(0.75), AppTheme.onboardingBackground, Color.backgroundPrimary],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                topChrome
                    .padding(.horizontal, 24)
                    .padding(.top, 10)

                phaseView
            }
        }
        .ignoresSafeArea(.keyboard)
        .onAppear {
            viewModel.configure(appContainer: appContainer, modelContext: modelContext, profile: profile)
            viewModel.applyDefaultValueIfNeeded()
        }
        .onChange(of: viewModel.phase) { _, _ in
            viewModel.applyDefaultValueIfNeeded()
        }
        .onChange(of: viewModel.currentSubStep) { _, _ in
            viewModel.applyDefaultValueIfNeeded()
        }
    }

    @ViewBuilder
    private var phaseView: some View {
        switch viewModel.phase {
        case .phase0:
            Phase0View(viewModel: viewModel)
        case .phase1:
            Phase1View(viewModel: viewModel)
        case .phase2:
            Phase2aView(viewModel: viewModel)
        case .phase2a:
            Phase2aView(viewModel: viewModel)
        case .phase2b:
            Phase2bView(viewModel: viewModel)
        case .phase2c:
            Phase2cView(viewModel: viewModel)
        case .phase2d:
            Phase2dView(viewModel: viewModel)
        case .phase3:
            Phase3View(viewModel: viewModel)
        case .phase4:
            Phase4View(viewModel: viewModel)
        case .phase5:
            Phase5View(viewModel: viewModel)
        case .phase6:
            Phase6View(viewModel: viewModel)
        case .phase7:
            Phase7View(viewModel: viewModel)
        }
    }

    private var topChrome: some View {
        HStack(spacing: 16) {
            Button {
                viewModel.goBack()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.brandPrimary)
                    .frame(width: 52, height: 52)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.82), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .opacity(viewModel.phase == .phase0 ? 0 : 1)
            .allowsHitTesting(viewModel.phase != .phase0)

            GeometryReader { proxy in
                let progress = viewModel.currentProgress
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.brandPrimary.opacity(0.08))
                        .frame(height: 14)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.48, green: 0.66, blue: 0.97),
                                    Color(red: 0.46, green: 0.84, blue: 0.72),
                                    Color(red: 0.53, green: 0.88, blue: 0.42)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: proxy.size.width * progress, height: 14)
                        .shadow(color: Color.brandPrimary.opacity(0.18), radius: 12, x: 0, y: 6)
                        .animation(.smooth(duration: 0.28), value: progress)
                }
            }
            .frame(height: 14)
        }
        .frame(height: 52)
    }
}

struct OnboardingScaffold<Content: View, Footer: View>: View {
    let title: String
    let subtitle: String?
    let scrollable: Bool
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    @State private var keyboardHeight: CGFloat = 0

    init(
        title: String,
        subtitle: String? = nil,
        scrollable: Bool = true,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) {
        self.title = title
        self.subtitle = subtitle
        self.scrollable = scrollable
        self.content = content()
        self.footer = footer()
    }

    var body: some View {
        VStack(spacing: 0) {
            if scrollable {
                ScrollView {
                    scaffoldContent
                        .padding(.bottom, 100)
                }
            } else {
                scaffoldContent
                    .frame(maxHeight: .infinity, alignment: .top)
            }

            footer
                .padding(.horizontal, 24)
                .padding(.top, 10)
                .padding(.bottom, keyboardHeight > 0 ? keyboardHeight : 16)
                .background(.ultraThinMaterial)
                .animation(.easeOut(duration: 0.25), value: keyboardHeight)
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

    private var scaffoldContent: some View {
        VStack(alignment: .center, spacing: 24) {
            Text(title)
                .font(.system(size: 34, weight: .black, design: .rounded))
                .foregroundStyle(Color.textPrimary)
                .multilineTextAlignment(.center)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 18, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.textSecondary)
                    .multilineTextAlignment(.center)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(24)
    }
}

struct PhasePager<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    let backAction: () -> Void
    let forwardAction: () -> Void
    let canContinue: Bool

    var body: some View {
        OnboardingScaffold(title: title, scrollable: false) {
            GeometryReader { proxy in
                content
                    .frame(width: proxy.size.width, height: max(proxy.size.height, 320), alignment: .top)
            }
        } footer: {
            HStack(spacing: 12) {
                Button {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    backAction()
                } label: {
                    Text("返回")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .frame(height: AppTheme.primaryButtonHeight)
                        .background(Color.backgroundPrimary.opacity(0.92))
                        .foregroundStyle(Color.brandPrimary)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.82), lineWidth: 1)
                        )
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    forwardAction()
                } label: {
                    Text("继续")
                        .frame(maxWidth: .infinity)
                        .contentShape(Capsule())
                }
                    .disabled(!canContinue)
                    .onboardingPrimaryButton()
            }
        }
    }
}

func onboardingInfoCard(title: String, detail: String) -> some View {
    VStack(alignment: .leading, spacing: 10) {
        Text(title)
            .font(.system(size: 20, weight: .bold, design: .rounded))
            .foregroundStyle(Color.textPrimary)
        Text(detail)
            .font(.system(size: 16, weight: .medium, design: .rounded))
            .foregroundStyle(Color.textSecondary)
    }
    .padding(20)
    .background(Color.backgroundPrimary)
    .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
    .overlay(
        RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
            .strokeBorder(Color.white.opacity(0.82), lineWidth: 1)
    )
    .shadow(color: Color.brandPrimary.opacity(0.08), radius: 14, x: 0, y: 5)
}

extension View {
    func keyboardDismissToolbar() -> some View {
        self.toolbar {
            ToolbarItem(placement: .keyboard) {
                HStack {
                    Spacer()
                    Button("完成") {
                        UIApplication.shared.sendAction(
                            #selector(UIResponder.resignFirstResponder),
                            to: nil, from: nil, for: nil
                        )
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    func onboardingInputShell() -> some View {
        self
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(Color.backgroundPrimary.opacity(0.96))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.84), lineWidth: 1)
            )
            .shadow(color: Color.brandPrimary.opacity(0.07), radius: 16, x: 0, y: 6)
    }

    func onboardingPrimaryButton() -> some View {
        self
            .font(.system(size: 17, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: AppTheme.primaryButtonHeight)
            .background(
                LinearGradient(
                    colors: [Color(red: 0.45, green: 0.61, blue: 0.91), Color.brandAccent],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .opacity(1)
            .clipShape(Capsule())
            .overlay {
                Capsule()
                    .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
            }
    }
}

extension OnboardingViewModel {
    var currentProgress: CGFloat {
        let base = switch phase {
        case .phase0: 0.05
        case .phase1: 0.14 + CGFloat(currentSubStep) / 8 * 0.26
        case .phase2: 0.42
        case .phase2a: 0.42
        case .phase2b: 0.47
        case .phase2c: 0.52
        case .phase2d: 0.58
        case .phase3: 0.62 + CGFloat(currentSubStep) / 4 * 0.14
        case .phase4: 0.76
        case .phase5: 0.84
        case .phase6: 0.92
        case .phase7: 1.0
        }
        return min(max(base, 0.02), 1)
    }
}

extension Binding where Value == String? {
    var bound: Binding<String> {
        Binding<String>(
            get: { wrappedValue ?? "" },
            set: { wrappedValue = $0.isEmpty ? nil : $0 }
        )
    }
}

extension Binding where Value == Double? {
    var bound: Binding<Double> {
        Binding<Double>(
            get: { wrappedValue ?? 0 },
            set: { wrappedValue = $0 == 0 ? nil : $0 }
        )
    }
}
