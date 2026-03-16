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
                progressBar
                    .padding(.horizontal, 24)
                    .padding(.top, 8)

                phaseView
            }
        }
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
            Phase2View(viewModel: viewModel)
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

    private var progressBar: some View {
        GeometryReader { proxy in
            let progress = viewModel.currentProgress
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.brandPrimary.opacity(0.08))
                    .frame(height: 4)
                Capsule()
                    .fill(Color.brandPrimary)
                    .frame(width: proxy.size.width * progress, height: 4)
                    .animation(.smooth(duration: 0.25), value: progress)
            }
        }
        .frame(height: 4)
    }
}

struct OnboardingScaffold<Content: View, Footer: View>: View {
    let title: String
    let subtitle: String?
    let scrollable: Bool
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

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
                .padding(.bottom, 16)
                .background(.ultraThinMaterial)
        }
    }

    private var scaffoldContent: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text(title)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(Color.brandPrimary)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 16))
                    .foregroundStyle(.secondary)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
                Button("返回") { backAction() }
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .frame(height: AppTheme.primaryButtonHeight)
                    .background(.white)
                    .foregroundStyle(Color.brandPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                Button("继续") { forwardAction() }
                    .disabled(!canContinue)
                    .onboardingPrimaryButton()
            }
        }
    }
}

func onboardingInfoCard(title: String, detail: String) -> some View {
    VStack(alignment: .leading, spacing: 10) {
        Text(title)
            .font(.system(size: 18, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.brandPrimary)
        Text(detail)
            .font(.system(size: 15))
            .foregroundStyle(.secondary)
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
    func onboardingPrimaryButton() -> some View {
        self
            .font(.system(size: 17, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: AppTheme.primaryButtonHeight)
            .background(Color.brandPrimary)
            .opacity(1)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
            }
    }
}

extension OnboardingViewModel {
    var currentProgress: CGFloat {
        let base = switch phase {
        case .phase0: 0.05
        case .phase1: 0.14 + CGFloat(currentSubStep) / 7 * 0.26
        case .phase2: 0.42 + CGFloat(currentSubStep) / 4 * 0.16
        case .phase3: 0.58 + CGFloat(currentSubStep) / 4 * 0.16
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
