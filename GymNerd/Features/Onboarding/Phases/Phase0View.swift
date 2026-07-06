import SwiftUI

struct Phase0View: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingScaffold(
            title: "先选一种接入方式",
            subtitle: "你可以自己配置模型，也可以先用内置体验模式继续。"
        ) {
            VStack(spacing: 16) {
                OptionCardGroup(
                    options: [
                        .init(value: OnboardingViewModel.ConnectionMode.byok, emoji: "🔑", label: "我自己有 API Key", subtitle: "自行选择 Provider、模型和 Key"),
                        .init(value: OnboardingViewModel.ConnectionMode.vip, emoji: "✨", label: "帮我搞定（VIP）", subtitle: "先用内置体验模式，后续再补配置")
                    ],
                    selection: $viewModel.connectionMode
                )

                if viewModel.connectionMode == .byok {
                    VStack(alignment: .leading, spacing: 14) {
                        Picker("Provider", selection: $viewModel.selectedProviderType) {
                            ForEach(OnboardingViewModel.ProviderChoice.allCases, id: \.self) { provider in
                                Text(provider.displayName).tag(provider)
                            }
                        }
                        .pickerStyle(.menu)

                        SecureField("输入 API Key", text: $viewModel.apiKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onSubmit { Task { await viewModel.validateProvider() } }
                            .gnInsetField()

                        TextField("模型名称，例如 deepseek-chat", text: $viewModel.modelName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .gnInsetField()
                    }
                    .padding(20)
                    .background(Color.backgroundPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.82), lineWidth: 1)
                    )
                    .shadow(color: Color.brandPrimary.opacity(0.08), radius: 14, x: 0, y: 5)
                } else if viewModel.connectionMode == .vip {
                    onboardingInfoCard(
                        title: "内置体验模式",
                        detail: "当前仓库还没有接入订阅端能力，Sprint 2 先提供完整 onboarding 流程和本地计划生成兜底。你后面仍然可以在设置页补上自己的模型。"
                    )
                }

                if let error = viewModel.providerValidationError {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .keyboardDismissToolbar()
        } footer: {
            Button {
                Task {
                    if viewModel.connectionMode == .byok {
                        await viewModel.validateProvider()
                    } else {
                        viewModel.advance()
                    }
                }
            } label: {
                if viewModel.isValidatingProvider {
                    SwiftUI.ProgressView()
                        .tint(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: AppTheme.primaryButtonHeight)
                        .contentShape(Capsule())
                } else {
                    Text(viewModel.connectionMode == .byok ? "验证并继续" : "继续")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .frame(height: AppTheme.primaryButtonHeight)
                        .contentShape(Capsule())
                }
            }
            .buttonStyle(.plain)
            .disabled(!viewModel.canContinuePhase0 || viewModel.isValidatingProvider)
            .onboardingPrimaryButton()
        }
    }
}
