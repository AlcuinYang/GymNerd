// GymNerd · Shared · 统一错误提示组件
import SwiftUI

struct GNErrorBanner: View {
    let error: LLMError
    var onDismiss: (() -> Void)? = nil
    var onAction: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: .spacingMD) {
            Image(systemName: iconName)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color.negative)

            VStack(alignment: .leading, spacing: .spacingXS) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)
                Text(message)
                    .font(.system(size: 13))
                    .foregroundStyle(Color.textSecondary)
            }

            Spacer()

            if let onAction {
                Button(actionLabel, action: onAction)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.brandPrimary)
            } else if let onDismiss {
                Button {
                    onDismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.textTertiary)
                }
            }
        }
        .padding(.spacingMD)
        .background(Color.negative.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: .radiusMD, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: .radiusMD, style: .continuous)
                .strokeBorder(Color.negative.opacity(0.2), lineWidth: 1)
        )
    }

    private var iconName: String {
        switch error {
        case .invalidAPIKey: "key.slash"
        case .networkError: "wifi.slash"
        case .modelNotSupported: "eye.slash"
        case .rateLimited: "clock.badge.exclamationmark"
        case .invalidResponse: "exclamationmark.triangle"
        }
    }

    private var title: String {
        switch error {
        case .invalidAPIKey: "API Key 无效"
        case .networkError: "网络连接失败"
        case .modelNotSupported: "模型不支持此功能"
        case .rateLimited: "请求过于频繁"
        case .invalidResponse: "响应异常"
        }
    }

    private var message: String {
        switch error {
        case .invalidAPIKey:
            "API Key 无效，请在设置中重新填写"
        case .networkError:
            "网络连接失败，请检查网络"
        case .modelNotSupported:
            "当前模型不支持此功能，请在设置中配置视觉模型"
        case .rateLimited:
            "请求太频繁，稍后再试"
        case .invalidResponse(let msg):
            msg.isEmpty ? "服务暂时没有返回有效结果，请稍后重试" : msg
        }
    }

    private var actionLabel: String {
        switch error {
        case .invalidAPIKey: "去设置"
        case .networkError: "重试"
        default: "好的"
        }
    }
}
