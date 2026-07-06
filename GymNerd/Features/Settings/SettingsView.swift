import SwiftUI
import SwiftData

private enum SettingsSheet: String, Identifiable {
    case profile
    case health
    case habits
    case sync
    case models

    var id: String { rawValue }
}

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appContainer: AppContainer
    @Query private var profiles: [UserProfile]
    @Query(sort: \BodyMetric.date, order: .reverse) private var bodyMetrics: [BodyMetric]

    @State private var restartHint: String?
    @State private var draftConfig = ProviderConfig.preset(for: .kimi)
    @State private var visionDraftConfig = ProviderConfig.preset(for: .kimi)
    @State private var useSeparateVisionProvider = false
    @State private var saveHint: String?
    @State private var healthSyncHint: String?
    @State private var isSyncingHealth = false
    @State private var showRestartOnboardingConfirmation = false
    @State private var showResetDataConfirmation = false
    @State private var activeSheet: SettingsSheet?
    @State private var profileDraftNickname = ""
    @State private var profileDraftBirthDate = Calendar.current.date(byAdding: .year, value: -25, to: .now) ?? .now
    @State private var profileDraftGender: Gender = .other
    @State private var profileDraftHeightCm = 170.0
    @State private var profileDraftGoal: Goal = .maintain
    @State private var profileDraftCurrentWeightKg = 65.0
    @State private var profileDraftTargetWeightKg = ""
    @State private var profileDraftTargetBodyFat = ""
    @State private var profileDraftTargetDate: Date? = nil
    @State private var profileDraftActivityLevel: ActivityLevel = .sedentary
    @State private var profileDraftOccupation: OccupationType = .other
    @State private var profileDraftCookingAbility: CookingAbility = .basic
    @State private var profileDraftTrainingLevel: TrainingLevel = .beginner
    @State private var profileDraftTrainingDays = 3
    @State private var profileDraftSessionDuration = 60
    @State private var profileDraftSleepHours = 8.0
    @State private var profileSaveHint: String?

    private let healthKitService = HealthKitService()
    private let completenessService = ProfileCompletenessService()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: .spacingLG) {
                    profileHeader
                    settingsSection(title: "个人资料") {
                        settingsRow(
                            title: "编辑资料",
                            subtitle: profileHeadline,
                            systemImage: "person.text.rectangle",
                            tint: Color.brandPrimary
                        ) {
                            activeSheet = .profile
                        }
                        settingsRow(
                            title: "Apple 健康",
                            subtitle: activeProfile?.lastHealthSyncAt == nil ? "同步健康画像和恢复数据" : "上次同步 \(activeProfile?.lastHealthSyncAt?.formatted(date: .numeric, time: .shortened) ?? "")",
                            systemImage: "heart.text.square.fill",
                            tint: Color(red: 0.93, green: 0.44, blue: 0.50)
                        ) {
                            activeSheet = .health
                        }
                    }

                    settingsSection(title: "健康习惯") {
                        settingsRow(
                            title: "补水与提醒",
                            subtitle: "\(dailyWaterGoal) ml / 天 · \(activeProfile?.hydrationReminderEnabled ?? false ? "提醒已开" : "提醒未开")",
                            systemImage: "drop.fill",
                            tint: Color(red: 0.42, green: 0.70, blue: 0.93)
                        ) {
                            activeSheet = .habits
                        }
                    }

                    settingsSection(title: "高级设置") {
                        settingsRow(
                            title: "数据同步",
                            subtitle: appContainer.cloudSyncEnabled ? "iCloud 已开启" : "本地存储中",
                            systemImage: "icloud.fill",
                            tint: Color.brandAccent
                        ) {
                            activeSheet = .sync
                        }
                        settingsRow(
                            title: "模型中心",
                            subtitle: "\(draftConfig.name) · \(draftConfig.model)",
                            systemImage: "sparkles.rectangle.stack.fill",
                            tint: Color.brandPrimary
                        ) {
                            activeSheet = .models
                        }
                    }

                    settingsSection(title: "测试与重置") {
                        settingsRow(
                            title: "重新体验引导",
                            subtitle: "重置个人资料并回到 onboarding",
                            systemImage: "arrow.counterclockwise.circle",
                            tint: Color.brandPrimary
                        ) {
                            showRestartOnboardingConfirmation = true
                        }
                        settingsRow(
                            title: "重置本地数据",
                            subtitle: "清空画像、计划、聊天和记录",
                            systemImage: "trash",
                            tint: Color.red.opacity(0.85),
                            destructive: true
                        ) {
                            showResetDataConfirmation = true
                        }
                    }
                }
                .padding(.horizontal, .spacingLG)
                .padding(.top, .spacingMD)
                .padding(.bottom, .spacingLG)
            }
            .toolbar(.hidden, for: .tabBar)
            .background(
                LinearGradient(
                    colors: [Color.brandLight, Color.backgroundSecondary, Color.backgroundPrimary],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog(
                "重新体验引导",
                isPresented: $showRestartOnboardingConfirmation,
                titleVisibility: .visible
            ) {
                Button("重新开始", role: .destructive) {
                    restartOnboarding()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("会清空当前个人资料并重新进入 onboarding，但保留饮食、训练、补水和聊天历史。")
            }
            .confirmationDialog(
                "重置本地数据",
                isPresented: $showResetDataConfirmation,
                titleVisibility: .visible
            ) {
                Button("清空并重置", role: .destructive) {
                    resetLocalData()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("会删除本地画像、计划、聊天、训练、饮食、补水和体重记录。Provider 配置会保留。")
            }
            .sheet(item: $activeSheet) { sheet in
                NavigationStack {
                    ScrollView {
                        VStack(spacing: .spacingLG) {
                            switch sheet {
                            case .profile:
                                sheetIntroCard(
                                    title: "编辑资料",
                                    subtitle: "把身体数据、目标和训练偏好放进分组入口里，浏览会轻很多。",
                                    systemImage: "person.crop.circle.badge.checkmark",
                                    tint: Color.brandPrimary
                                )
                                sheetListSection(title: "身体与目标") {
                                    profileTextField(title: "昵称", text: $profileDraftNickname, placeholder: "训练者")
                                    profileMenuPicker(title: "性别", selection: $profileDraftGender, options: Gender.allCases, label: \.displayName)
                                    profileDatePicker(title: "生日", selection: $profileDraftBirthDate)
                                    profileDecimalField(title: "身高", value: $profileDraftHeightCm, suffix: "cm")
                                    profileMenuPicker(title: "目标", selection: $profileDraftGoal, options: Goal.allCases, label: \.displayName)
                                    profileDecimalField(title: "当前体重", value: $profileDraftCurrentWeightKg, suffix: "kg")
                                    profileTextField(title: "目标体重", text: $profileDraftTargetWeightKg, placeholder: "可留空")
                                    profileTextField(title: "目标体脂", text: $profileDraftTargetBodyFat, placeholder: "可留空")
                                    profileOptionalDateRow(title: "目标日期", selection: $profileDraftTargetDate)
                                }
                                sheetListSection(title: "生活方式与训练偏好") {
                                    profileMenuPicker(title: "职业", selection: $profileDraftOccupation, options: OccupationType.allCases, label: \.displayName)
                                    profileMenuPicker(title: "活动水平", selection: $profileDraftActivityLevel, options: ActivityLevel.allCases, label: \.displayName)
                                    profileMenuPicker(title: "烹饪能力", selection: $profileDraftCookingAbility, options: CookingAbility.allCases, label: \.displayName)
                                    profileMenuPicker(title: "训练经验", selection: $profileDraftTrainingLevel, options: TrainingLevel.allCases, label: \.displayName)
                                    profileDecimalField(title: "睡眠", value: $profileDraftSleepHours, suffix: "小时")
                                    profileStepperRow(title: "每周训练", value: $profileDraftTrainingDays, suffix: "天")
                                    profileStepperRow(title: "单次时长", value: $profileDraftSessionDuration, suffix: "分钟")
                                }
                                Button {
                                    saveProfileEdits()
                                } label: {
                                    Text("保存资料")
                                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 15)
                                        .background(
                                            LinearGradient(
                                                colors: [Color.brandPrimary, Color.brandAccent],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                if let profileSaveHint {
                                    sheetInlineNote(profileSaveHint)
                                }
                            case .health:
                                sheetIntroCard(
                                    title: "Apple 健康",
                                    subtitle: "同步基础画像、恢复状态和活动趋势，让建议更接近你当下的状态。",
                                    systemImage: "heart.text.square.fill",
                                    tint: Color(red: 0.93, green: 0.44, blue: 0.50)
                                )
                                sheetListSection(title: "同步状态") {
                                    sheetValueRow(title: "连接状态", value: activeProfile?.healthKitConnected == true ? "已连接" : "未连接")
                                    sheetValueRow(title: "上次同步", value: activeProfile?.lastHealthSyncAt?.formatted(date: .numeric, time: .shortened) ?? "尚未同步")
                                    sheetValueRow(title: "最近训练", value: "\(activeProfile?.workoutCount14d ?? 0) 次 / 14 天")
                                }
                                sheetListSection(title: "已同步数据") {
                                    sheetValueRow(title: "睡眠", value: healthValue(activeProfile?.averageSleepHours7d, suffix: "h"))
                                    sheetValueRow(title: "静息心率", value: healthValue(activeProfile?.restingHeartRateBpm, suffix: "bpm", decimals: 0))
                                    sheetValueRow(title: "步数均值", value: healthValue(activeProfile?.averageSteps7d, suffix: "步", decimals: 0))
                                    sheetValueRow(title: "活动热量", value: healthValue(activeProfile?.averageActiveCalories7d, suffix: "kcal", decimals: 0))
                                    sheetValueRow(title: "最近体重", value: latestMetric?.weightKg.map { "\($0.formatted(.number.precision(.fractionLength(1)))) kg" } ?? "未同步")
                                    sheetValueRow(title: "最近体脂", value: latestMetric?.bodyFatPercent.map { "\($0.formatted(.number.precision(.fractionLength(1)))) %" } ?? "未同步")
                                }
                                if let healthSyncHint {
                                    sheetInlineNote(healthSyncHint)
                                } else {
                                    sheetInlineNote("连接后可自动补全身高、体重、体脂、睡眠、静息心率、步数、活动热量和训练记录。")
                                }
                                Button {
                                    Task { await syncHealthData() }
                                } label: {
                                    HStack(spacing: 10) {
                                        if isSyncingHealth {
                                            SwiftUI.ProgressView()
                                                .tint(.white)
                                        } else {
                                            Image(systemName: "heart.text.square.fill")
                                        }
                                        Text(isSyncingHealth ? "同步中..." : "同步 Apple 健康")
                                    }
                                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 15)
                                    .background(
                                        LinearGradient(
                                            colors: [Color.brandPrimary, Color.brandAccent],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .disabled(isSyncingHealth)
                            case .habits:
                                sheetIntroCard(
                                    title: "补水与提醒",
                                    subtitle: "把最常看的习惯数据放在前面，后续再扩展到恢复和体重提醒。",
                                    systemImage: "drop.fill",
                                    tint: Color(red: 0.42, green: 0.70, blue: 0.93)
                                )
                                sheetListSection(title: "补水计划") {
                                    sheetValueRow(title: "饮水目标", value: "\(dailyWaterGoal) ml / 天")
                                    sheetValueRow(title: "饮水提醒", value: (activeProfile?.hydrationReminderEnabled ?? false) ? "已开启" : "未开启")
                                    sheetValueRow(title: "提醒频率", value: "每 \(activeProfile?.hydrationReminderIntervalMin ?? 60) 分钟")
                                    sheetValueRow(title: "提醒时间窗", value: hydrationWindow)
                                }
                            case .sync:
                                sheetIntroCard(
                                    title: "数据同步",
                                    subtitle: "同步策略单独收纳在这里，避免干扰个人资料首页。",
                                    systemImage: "icloud.fill",
                                    tint: Color.brandAccent
                                )
                                sheetListSection(title: "CloudKit") {
                                    Toggle(isOn: Binding(
                                        get: { appContainer.cloudSyncEnabled },
                                        set: { newValue in
                                            if appContainer.setCloudSyncEnabled(newValue) == false {
                                                restartHint = "未检测到 iCloud 登录状态，请先在系统设置中登录 Apple ID。"
                                            } else {
                                                restartHint = "同步设置已更新。若当前页面数据未立即刷新，重新启动 App 即可。"
                                            }
                                        }
                                    )) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("开启 iCloud 同步")
                                                .font(.system(size: 17, weight: .semibold, design: .rounded))
                                                .foregroundStyle(Color.textPrimary)
                                            Text(appContainer.cloudAccountAvailable ? "使用 CloudKit 自动同步数据" : "请先在系统设置中登录 Apple ID")
                                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                                .foregroundStyle(Color.textSecondary)
                                        }
                                    }
                                    .disabled(appContainer.cloudAccountAvailable == false)
                                    .tint(Color.brandPrimary)
                                }
                                if let restartHint {
                                    sheetInlineNote(restartHint)
                                }
                            case .models:
                                sheetIntroCard(
                                    title: "模型中心",
                                    subtitle: "把主模型、视觉模型和 Provider 配置收进一个更轻的高级页里。",
                                    systemImage: "sparkles.rectangle.stack.fill",
                                    tint: Color.brandPrimary
                                )
                                sheetListSection(title: "主 Provider") {
                                    VStack(alignment: .leading, spacing: .spacingSM) {
                                        Text("服务商")
                                            .font(.footnote.weight(.semibold))
                                            .foregroundStyle(Color.textSecondary)
                                        Picker("服务商", selection: Binding(
                                            get: { draftConfig.providerType },
                                            set: { newType in
                                                let storedKey = appContainer.storedAPIKey(for: newType)
                                                var config = ProviderConfig.preset(for: newType)
                                                config.apiKey = storedKey
                                                draftConfig = config
                                            }
                                        )) {
                                            ForEach([ProviderType.kimi, .deepseek, .qwen, .glm, .doubao, .openai, .anthropic, .ollama, .custom], id: \.self) { type in
                                                Text(label(for: type)).tag(type)
                                            }
                                        }
                                        .pickerStyle(.menu)
                                    }
                                    providerField("Base URL", text: Binding(
                                        get: { draftConfig.baseURL.absoluteString },
                                        set: { newValue in
                                            if let url = URL(string: newValue), newValue.isEmpty == false {
                                                draftConfig.baseURL = url
                                            }
                                        }
                                    ))
                                    providerField("主模型", text: $draftConfig.model)
                                    providerField("Vision 模型", text: Binding(
                                        get: { draftConfig.visionModel ?? "" },
                                        set: { draftConfig.visionModel = $0.isEmpty ? nil : $0 }
                                    ))
                                    providerField("API Key", text: $draftConfig.apiKey, prompt: "sk-... 或 moonshot key", privacy: true)
                                    Toggle("启用工具调用", isOn: $draftConfig.supportsToolUse)
                                        .tint(Color.brandPrimary)
                                    Toggle("启用视觉模型", isOn: $draftConfig.supportsVision)
                                        .tint(Color.brandPrimary)
                                }
                                sheetListSection(title: "视觉 Provider") {
                                    Toggle("使用独立视觉 Provider", isOn: $useSeparateVisionProvider)
                                        .tint(Color.brandPrimary)
                                    if useSeparateVisionProvider {
                                        VStack(alignment: .leading, spacing: .spacingSM) {
                                            Text("视觉服务商")
                                                .font(.footnote.weight(.semibold))
                                                .foregroundStyle(Color.textSecondary)
                                            Picker("视觉服务商", selection: Binding(
                                                get: { visionDraftConfig.providerType },
                                                set: { newType in
                                                    let storedKey = appContainer.storedVisionAPIKey(for: newType)
                                                    var config = ProviderConfig.preset(for: newType)
                                                    config.apiKey = storedKey
                                                    config.supportsVision = true
                                                    config.model = config.visionModel ?? config.model
                                                    visionDraftConfig = config
                                                }
                                            )) {
                                                ForEach([ProviderType.kimi, .qwen, .glm, .openai, .anthropic, .custom], id: \.self) { type in
                                                    Text(label(for: type)).tag(type)
                                                }
                                            }
                                            .pickerStyle(.menu)
                                        }
                                        providerField("Vision Base URL", text: Binding(
                                            get: { visionDraftConfig.baseURL.absoluteString },
                                            set: { newValue in
                                                if let url = URL(string: newValue), newValue.isEmpty == false {
                                                    visionDraftConfig.baseURL = url
                                                }
                                            }
                                        ))
                                        providerField("Vision 模型", text: Binding(
                                            get: { visionDraftConfig.visionModel ?? visionDraftConfig.model },
                                            set: {
                                                visionDraftConfig.visionModel = $0.isEmpty ? nil : $0
                                                if $0.isEmpty == false {
                                                    visionDraftConfig.model = $0
                                                }
                                            }
                                        ))
                                        providerField("Vision API Key", text: $visionDraftConfig.apiKey, prompt: "vision key", privacy: true)
                                    } else {
                                        Text("关闭后，视觉能力会直接复用主 Provider 的 visionModel。")
                                            .font(.system(size: 14, weight: .medium, design: .rounded))
                                            .foregroundStyle(Color.textSecondary)
                                    }
                                }
                                Button {
                                    appContainer.updatePrimaryProviderConfig(draftConfig)
                                    appContainer.configureVisionProvider(
                                        useSeparateVisionProvider ? visionDraftConfig : nil,
                                        enabled: useSeparateVisionProvider
                                    )
                                    saveHint = draftConfig.apiKey.isEmpty
                                        ? "Provider 已保存。当前未填 API Key，Chat 会回退到本地规则。"
                                        : "\(draftConfig.name) 已保存并设为主 Provider。"
                                } label: {
                                    Text("保存并应用")
                                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 15)
                                        .background(
                                            LinearGradient(
                                                colors: [Color.brandPrimary, Color.brandAccent],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                if let saveHint {
                                    sheetInlineNote(saveHint)
                                }
                            }
                        }
                        .padding(.horizontal, .spacingLG)
                        .padding(.vertical, .spacingLG)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .background(
                        LinearGradient(
                            colors: [Color.brandLight, Color.backgroundSecondary, Color.backgroundPrimary],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .ignoresSafeArea()
                    )
                    .toolbar(.hidden, for: .tabBar)
                    .navigationTitle(sheetTitle(for: sheet))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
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
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("完成") {
                                activeSheet = nil
                            }
                        }
                    }
                }
            }
            .onAppear {
                appContainer.refreshCloudAccountStatus()
                draftConfig = appContainer.primaryProviderConfig
                useSeparateVisionProvider = appContainer.separateVisionProviderEnabled
                visionDraftConfig = appContainer.visionProviderConfig ?? appContainer.primaryProviderConfig
                seedProfileDraft()
            }
            .onChange(of: activeSheet) { _, newValue in
                if newValue == .profile {
                    seedProfileDraft()
                }
            }
        }
    }

    private var activeProfile: UserProfile? { profiles.first }

    private var latestMetric: BodyMetric? { bodyMetrics.first }

    private var profileHeader: some View {
        VStack(spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("个人资料")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.textPrimary)
                    Text("把常用设置收进入口，首页只保留最重要的信息。")
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.textSecondary)
                }
                Spacer()
            }

            GNCard {
                HStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color.brandLight, Color.backgroundTertiary],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 42))
                            .foregroundStyle(Color.brandPrimary.opacity(0.88))
                    }
                    .frame(width: 78, height: 78)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(activeProfileName)
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.textPrimary)
                        Text(activeProfile?.primaryGoal.displayName ?? "还没设置目标")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.textSecondary)
                        HStack(spacing: 8) {
                            summaryPill(title: "完整度", value: "\(completenessScore)%")
                            summaryPill(title: "训练", value: trainingRhythm)
                        }
                    }

                    Spacer()
                }
            }
        }
    }

    private var profileHero: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        GNChip(title: activeProfile?.healthKitConnected == true ? "已连接 Apple 健康" : "个人资料", tint: Color.white.opacity(0.18), foreground: .white)
                        Text(activeProfileName)
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(profileHeadline)
                            .foregroundStyle(Color.white.opacity(0.84))
                    }
                    Spacer()
                    Image(systemName: "person.crop.circle.badge.checkmark")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.86))
                }

                HStack(spacing: .spacingSM) {
                    heroCapsule(title: "资料完整度", value: "\(completenessScore)%")
                    heroCapsule(title: "训练节奏", value: trainingRhythm)
                }

                HStack(spacing: .spacingSM) {
                    heroCapsule(title: "目标", value: activeProfile?.primaryGoal.displayName ?? "待填写")
                    heroCapsule(title: "饮水目标", value: "\(dailyWaterGoal) ml")
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: .radiusMD, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.brandPrimary, Color.brandAccent],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
    }

    private func settingsSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(Color.textSecondary)
                .padding(.horizontal, 4)

            GNCard {
                VStack(spacing: 0) {
                    content()
                }
            }
        }
    }

    private func settingsRow(
        title: String,
        subtitle: String,
        systemImage: String,
        tint: Color,
        destructive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(tint.opacity(destructive ? 0.12 : 0.14))
                    Image(systemName: systemImage)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 42, height: 42)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(destructive ? Color.red.opacity(0.88) : Color.textPrimary)
                    Text(subtitle)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.textSecondary)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.textTertiary)
            }
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) {
            Divider()
                .opacity(0.55)
        }
    }

    private func sheetIntroCard(title: String, subtitle: String, systemImage: String, tint: Color) -> some View {
        GNCard {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(tint.opacity(0.14))
                    Image(systemName: systemImage)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 56, height: 56)

                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.textPrimary)
                    Text(subtitle)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.textSecondary)
                }

                Spacer()
            }
        }
    }

    private func sheetListSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(Color.textSecondary)
                .padding(.horizontal, 4)

            GNCard {
                VStack(alignment: .leading, spacing: .spacingMD) {
                    content()
                }
            }
        }
    }

    private func sheetValueRow(title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(title)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.textSecondary)
                .frame(width: 88, alignment: .leading)

            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)
        }
        .padding(.vertical, 2)
    }

    private func profileTextField(title: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.textSecondary)
            TextField(placeholder, text: text)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(Color.backgroundSecondary.opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private func profileDecimalField(title: String, value: Binding<Double>, suffix: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.textSecondary)
            HStack(spacing: 10) {
                TextField("", value: value, format: .number.precision(.fractionLength(0...1)))
                    .keyboardType(.decimalPad)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.textPrimary)
                Text(suffix)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.textSecondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color.backgroundSecondary.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private func profileMenuPicker<Value: Hashable>(
        title: String,
        selection: Binding<Value>,
        options: some RandomAccessCollection<Value>,
        label: @escaping (Value) -> String
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.textSecondary)
            Picker(title, selection: selection) {
                ForEach(Array(options), id: \.self) { option in
                    Text(label(option)).tag(option)
                }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color.backgroundSecondary.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private func profileDatePicker(title: String, selection: Binding<Date>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.textSecondary)
            DatePicker("", selection: selection, displayedComponents: .date)
                .datePickerStyle(.compact)
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(Color.backgroundSecondary.opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private func profileOptionalDateRow(title: String, selection: Binding<Date?>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.textSecondary)
                Spacer()
                if selection.wrappedValue != nil {
                    Button("清空") {
                        selection.wrappedValue = nil
                    }
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.brandPrimary)
                }
            }
            DatePicker(
                "",
                selection: Binding(
                    get: { selection.wrappedValue ?? .now },
                    set: { selection.wrappedValue = $0 }
                ),
                displayedComponents: .date
            )
            .datePickerStyle(.compact)
            .labelsHidden()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color.backgroundSecondary.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private func profileStepperRow(title: String, value: Binding<Int>, suffix: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.textSecondary)
            Spacer()
            Button {
                value.wrappedValue = max(1, value.wrappedValue - 1)
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color.brandPrimary)
                    .frame(width: 32, height: 32)
                    .background(Color.brandLight)
                    .clipShape(Circle())
            }
            Text("\(value.wrappedValue)\(suffix)")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(Color.textPrimary)
                .frame(minWidth: 74)
            Button {
                value.wrappedValue += 1
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color.brandPrimary)
                    .frame(width: 32, height: 32)
                    .background(Color.brandLight)
                    .clipShape(Circle())
            }
        }
        .padding(.vertical, 10)
    }

    private func sheetInlineNote(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14, weight: .medium, design: .rounded))
            .foregroundStyle(Color.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }

    private var healthSyncCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingLG) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Apple 健康")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.textPrimary)
                        Text("同步基础健康画像和恢复数据，让建议更贴近你当前状态。")
                            .font(.footnote)
                            .foregroundStyle(Color.textSecondary)
                    }
                    Spacer()
                    GNChip(
                        title: activeProfile?.healthKitConnected == true ? "已同步" : "未连接",
                        tint: (activeProfile?.healthKitConnected == true ? Color.brandLight : Color.backgroundSecondary),
                        foreground: Color.brandPrimary
                    )
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: .spacingSM) {
                    infoMetric(title: "睡眠", value: healthValue(activeProfile?.averageSleepHours7d, suffix: "h"))
                    infoMetric(title: "静息心率", value: healthValue(activeProfile?.restingHeartRateBpm, suffix: "bpm", decimals: 0))
                    infoMetric(title: "步数均值", value: healthValue(activeProfile?.averageSteps7d, suffix: "步", decimals: 0))
                    infoMetric(title: "活动热量", value: healthValue(activeProfile?.averageActiveCalories7d, suffix: "kcal", decimals: 0))
                }

                if let latestMetric {
                    HStack(spacing: .spacingSM) {
                        if let weight = latestMetric.weightKg {
                            summaryPill(title: "体重", value: "\(weight.formatted(.number.precision(.fractionLength(1)))) kg")
                        }
                        if let bodyFat = latestMetric.bodyFatPercent {
                            summaryPill(title: "体脂", value: "\(bodyFat.formatted(.number.precision(.fractionLength(1)))) %")
                        }
                    }
                }

                if let lastSync = activeProfile?.lastHealthSyncAt {
                    Text("上次同步：\(lastSync.formatted(date: .numeric, time: .shortened))，最近 14 天训练 \(activeProfile?.workoutCount14d ?? 0) 次。")
                        .font(.footnote)
                        .foregroundStyle(Color.textSecondary)
                } else {
                    Text("连接后可自动补全身高、体重、体脂、睡眠、静息心率、步数、活动热量和训练记录。")
                        .font(.footnote)
                        .foregroundStyle(Color.textSecondary)
                }

                if let healthSyncHint {
                    Text(healthSyncHint)
                        .font(.footnote)
                        .foregroundStyle(Color.textSecondary)
                }

                Button {
                    Task { await syncHealthData() }
                } label: {
                    HStack(spacing: 10) {
                        if isSyncingHealth {
                            SwiftUI.ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "heart.text.square.fill")
                        }
                        Text(isSyncingHealth ? "同步中..." : "同步 Apple 健康")
                    }
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        LinearGradient(
                            colors: [Color.brandPrimary, Color.brandAccent],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: .radiusLG, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(isSyncingHealth)
            }
        }
    }

    private var profileOverviewCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingLG) {
                sectionHeader(title: "身体与目标", subtitle: "这里决定计划目标、热量建议和阶段节奏。")

                VStack(spacing: .spacingSM) {
                    infoRow(title: "昵称", value: activeProfileName)
                    infoRow(title: "性别", value: activeProfile?.gender.displayName ?? "待填写")
                    infoRow(title: "生日", value: birthDateText)
                    infoRow(title: "身高", value: heightText)
                    infoRow(title: "目标", value: activeProfile?.primaryGoal.displayName ?? "待填写")
                    infoRow(title: "目标体重", value: optionalNumber(activeProfile?.targetWeightKg, suffix: "kg"))
                    infoRow(title: "目标体脂", value: optionalNumber(activeProfile?.targetBodyFatPercent, suffix: "%"))
                    infoRow(title: "目标日期", value: targetDateText)
                }
            }
        }
    }

    private var lifestyleCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingLG) {
                sectionHeader(title: "生活方式与训练偏好", subtitle: "这些信息会影响训练难度、菜单风格和对话建议。")

                VStack(spacing: .spacingSM) {
                    infoRow(title: "职业", value: occupationText)
                    infoRow(title: "活动水平", value: activeProfile?.activityLevel.displayName ?? "待填写")
                    infoRow(title: "睡眠", value: sleepText)
                    infoRow(title: "烹饪能力", value: activeProfile?.cookingAbility.displayName ?? "待填写")
                    infoRow(title: "饮食限制", value: dietaryText)
                    infoRow(title: "口味偏好", value: cuisineText)
                    infoRow(title: "训练经验", value: activeProfile?.trainingExperience.displayName ?? "待填写")
                    infoRow(title: "可用器械", value: equipmentText)
                    infoRow(title: "每周训练", value: trainingRhythm)
                    infoRow(title: "身体限制", value: injuryText)
                }
            }
        }
    }

    private var hydrationCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingLG) {
                sectionHeader(title: "健康习惯", subtitle: "先把补水和提醒放到这里，后续可继续扩展体重和恢复提醒。")

                VStack(spacing: .spacingSM) {
                    infoRow(title: "饮水目标", value: "\(dailyWaterGoal) ml / 天")
                    infoRow(title: "饮水提醒", value: (activeProfile?.hydrationReminderEnabled ?? false) ? "已开启" : "未开启")
                    infoRow(title: "提醒频率", value: "每 \(activeProfile?.hydrationReminderIntervalMin ?? 60) 分钟")
                    infoRow(title: "提醒时间窗", value: hydrationWindow)
                }
            }
        }
    }

    private var advancedHero: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        GNChip(title: "高级设置", tint: Color.white.opacity(0.18), foreground: .white)
                        Text("模型与同步")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("模型连接和数据同步继续保留在底部，避免干扰个人资料主内容。")
                            .foregroundStyle(Color.white.opacity(0.8))
                    }
                    Spacer()
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.86))
                }

                HStack(spacing: .spacingSM) {
                    heroCapsule(title: "当前 Provider", value: draftConfig.name)
                    heroCapsule(title: "主模型", value: draftConfig.model)
                }

                if let saveHint {
                    Text(saveHint)
                        .font(.footnote)
                        .foregroundStyle(Color.white.opacity(0.82))
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: .radiusMD, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.brandPrimary, Color.brandAccent],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
    }

    private var dataSyncCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                Text("数据同步")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.textPrimary)

                Toggle(isOn: Binding(
                    get: { appContainer.cloudSyncEnabled },
                    set: { newValue in
                        if appContainer.setCloudSyncEnabled(newValue) == false {
                            restartHint = "未检测到 iCloud 登录状态，请先在系统设置中登录 Apple ID。"
                        } else {
                            restartHint = "同步设置已更新。若当前页面数据未立即刷新，重新启动 App 即可。"
                        }
                    }
                )) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("开启 iCloud 同步")
                            .foregroundStyle(Color.textPrimary)
                        Text(appContainer.cloudAccountAvailable ? "使用 CloudKit 自动同步数据" : "请先在系统设置中登录 Apple ID")
                            .font(.footnote)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
                .disabled(appContainer.cloudAccountAvailable == false)
                .tint(Color.brandPrimary)

                if let restartHint {
                    Text(restartHint)
                        .font(.footnote)
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
    }

    private var providerConfigCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingLG) {
                Text("Provider 配置")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.textPrimary)

                VStack(alignment: .leading, spacing: .spacingSM) {
                    Text("服务商")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.textSecondary)
                    Picker("服务商", selection: Binding(
                        get: { draftConfig.providerType },
                        set: { newType in
                            let storedKey = appContainer.storedAPIKey(for: newType)
                            var config = ProviderConfig.preset(for: newType)
                            config.apiKey = storedKey
                            draftConfig = config
                        }
                    )) {
                        ForEach([ProviderType.kimi, .deepseek, .qwen, .glm, .doubao, .openai, .anthropic, .ollama, .custom], id: \.self) { type in
                            Text(label(for: type)).tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                }

                settingsGroup(title: "连接参数") {
                    providerField("Base URL", text: Binding(
                        get: { draftConfig.baseURL.absoluteString },
                        set: { newValue in
                            if let url = URL(string: newValue), newValue.isEmpty == false {
                                draftConfig.baseURL = url
                            }
                        }
                    ))

                    providerField("主模型", text: $draftConfig.model)
                    providerField("Vision 模型", text: Binding(
                        get: { draftConfig.visionModel ?? "" },
                        set: { draftConfig.visionModel = $0.isEmpty ? nil : $0 }
                    ))
                    providerField("API Key", text: $draftConfig.apiKey, prompt: "sk-... 或 moonshot key", privacy: true)
                }

                settingsGroup(title: "能力开关") {
                    Toggle("启用工具调用", isOn: $draftConfig.supportsToolUse)
                        .tint(Color.brandPrimary)
                    Toggle("启用视觉模型", isOn: $draftConfig.supportsVision)
                        .tint(Color.brandPrimary)
                }

                GNButton(title: "保存并应用") {
                    appContainer.updatePrimaryProviderConfig(draftConfig)
                    appContainer.configureVisionProvider(
                        useSeparateVisionProvider ? visionDraftConfig : nil,
                        enabled: useSeparateVisionProvider
                    )
                    saveHint = draftConfig.apiKey.isEmpty
                        ? "Provider 已保存。当前未填 API Key，Chat 会回退到本地规则。"
                        : "\(draftConfig.name) 已保存并设为主 Provider。"
                }
            }
        }
    }

    private var visionConfigCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingLG) {
                Text("Vision Provider")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.textPrimary)

                Toggle("使用独立视觉 Provider", isOn: $useSeparateVisionProvider)
                    .tint(Color.brandPrimary)

                if useSeparateVisionProvider {
                    settingsGroup(title: "视觉连接参数") {
                        VStack(alignment: .leading, spacing: .spacingSM) {
                            Text("视觉服务商")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.textSecondary)
                            Picker("视觉服务商", selection: Binding(
                                get: { visionDraftConfig.providerType },
                                set: { newType in
                                    let storedKey = appContainer.storedVisionAPIKey(for: newType)
                                    var config = ProviderConfig.preset(for: newType)
                                    config.apiKey = storedKey
                                    config.supportsVision = true
                                    config.model = config.visionModel ?? config.model
                                    visionDraftConfig = config
                                }
                            )) {
                                ForEach([ProviderType.kimi, .qwen, .glm, .openai, .anthropic, .custom], id: \.self) { type in
                                    Text(label(for: type)).tag(type)
                                }
                            }
                            .pickerStyle(.menu)
                        }

                        providerField("Vision Base URL", text: Binding(
                            get: { visionDraftConfig.baseURL.absoluteString },
                            set: { newValue in
                                if let url = URL(string: newValue), newValue.isEmpty == false {
                                    visionDraftConfig.baseURL = url
                                }
                            }
                        ))
                        providerField("Vision 模型", text: Binding(
                            get: { visionDraftConfig.visionModel ?? visionDraftConfig.model },
                            set: {
                                visionDraftConfig.visionModel = $0.isEmpty ? nil : $0
                                if $0.isEmpty == false {
                                    visionDraftConfig.model = $0
                                }
                            }
                        ))
                        providerField("Vision API Key", text: $visionDraftConfig.apiKey, prompt: "vision key", privacy: true)
                    }
                } else {
                    Text("关闭后，视觉能力会直接复用主 Provider 的 `visionModel`。")
                        .font(.footnote)
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
    }

    private var dangerZoneCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingLG) {
                sectionHeader(title: "测试与重置", subtitle: "由于当前还没有真正的账号体系，这里提供测试 onboarding 和清理本地数据的入口。")

                actionButton(
                    title: "重新体验引导",
                    subtitle: "清空个人资料并重新进入 onboarding，保留历史日志",
                    systemImage: "arrow.counterclockwise.circle"
                ) {
                    showRestartOnboardingConfirmation = true
                }

                actionButton(
                    title: "重置本地数据",
                    subtitle: "删除本地画像、计划、聊天、训练、饮食、补水和体重记录",
                    systemImage: "trash",
                    destructive: true
                ) {
                    showResetDataConfirmation = true
                }
            }
        }
    }

    private var activeProfileName: String {
        guard let profile = activeProfile else { return "训练者" }
        return profile.nickname.isEmpty ? "训练者" : profile.nickname
    }

    private var profileHeadline: String {
        let age = ageText
        let height = heightText
        let weight = latestMetric?.weightKg.map { "\($0.formatted(.number.precision(.fractionLength(1)))) kg" } ?? "体重待同步"
        return [age, height, weight].filter { $0.isEmpty == false }.joined(separator: " · ")
    }

    private var completenessScore: Int {
        completenessService.score(profile: activeProfile)
    }

    private var trainingRhythm: String {
        "\(activeProfile?.trainingDaysPerWeek ?? 0) 天 / \(activeProfile?.sessionDurationMin ?? 0) 分钟"
    }

    private var dailyWaterGoal: Int {
        activeProfile?.dailyWaterGoalMl ?? 2000
    }

    private var birthDateText: String {
        guard let profile = activeProfile else { return "待填写" }
        return Calendar.current.isDateInToday(profile.birthDate) ? "待填写" : profile.birthDate.formatted(date: .abbreviated, time: .omitted)
    }

    private var ageText: String {
        guard let profile = activeProfile,
              Calendar.current.isDateInToday(profile.birthDate) == false else { return "" }
        let years = Calendar.current.dateComponents([.year], from: profile.birthDate, to: .now).year ?? 0
        return years > 0 ? "\(years) 岁" : ""
    }

    private var heightText: String {
        guard let height = activeProfile?.heightCm, height > 0 else { return "待填写" }
        return "\(height.formatted(.number.precision(.fractionLength(0)))) cm"
    }

    private var targetDateText: String {
        guard let date = activeProfile?.targetDate else { return "未设置" }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    private var occupationText: String {
        guard let profile = activeProfile else { return "待填写" }
        if profile.occupation == .other, profile.occupationDetail.isEmpty == false {
            return profile.occupationDetail
        }
        return profile.occupation.displayName
    }

    private var sleepText: String {
        if let synced = activeProfile?.averageSleepHours7d {
            return "\(synced.formatted(.number.precision(.fractionLength(1)))) 小时（近 7 天）"
        }
        let fallback = activeProfile?.sleepHoursPerDay ?? 0
        return fallback > 0 ? "\(fallback.formatted(.number.precision(.fractionLength(1)))) 小时 / 天" : "待填写"
    }

    private var dietaryText: String {
        guard let profile = activeProfile else { return "无限制" }
        let titles = profile.dietaryRestrictions.map(\.displayName).filter { $0 != "无限制" }
        return titles.isEmpty ? "无限制" : titles.joined(separator: "、")
    }

    private var cuisineText: String {
        let values = activeProfile?.cuisinePreferences.filter { $0.isEmpty == false } ?? []
        return values.isEmpty ? "未设置" : values.joined(separator: "、")
    }

    private var equipmentText: String {
        guard let profile = activeProfile else { return "待填写" }
        switch profile.trainingVenue {
        case .commercial:
            return "商业健身房全套器械"
        case .bodyweight:
            return "徒手，无额外器械"
        case .homeGym:
            let values = profile.availableEquipment.map(\.displayName)
            return values.isEmpty ? "未指定" : values.joined(separator: "、")
        }
    }

    private var injuryText: String {
        let value = activeProfile?.injuriesOrLimitations.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? "无" : value
    }

    private var hydrationWindow: String {
        "\(formattedHour(activeProfile?.hydrationReminderStartHour ?? 8)):00 - \(formattedHour(activeProfile?.hydrationReminderEndHour ?? 22)):00"
    }

    private func syncHealthData() async {
        guard let profile = activeProfile else { return }
        guard healthKitService.isAvailable else {
            healthSyncHint = "当前设备不支持 Apple 健康，建议在真机上测试。"
            return
        }

        isSyncingHealth = true
        defer { isSyncingHealth = false }

        do {
            try await healthKitService.requestAuthorization()
            let snapshot = try await healthKitService.fetchSyncSnapshot()
            apply(snapshot: snapshot, to: profile)
            let importedWorkouts = importRecentWorkouts(snapshot.recentWorkouts)
            try modelContext.save()

            healthSyncHint = importedWorkouts > 0
                ? "已同步 \(snapshot.syncedItemCount) 项健康数据，并导入 \(importedWorkouts) 条训练记录。"
                : "已同步 \(snapshot.syncedItemCount) 项健康数据。"
        } catch {
            healthSyncHint = error.localizedDescription
        }
    }

    private func apply(snapshot: HealthSyncSnapshot, to profile: UserProfile) {
        if let birthDate = snapshot.birthDate {
            profile.birthDate = birthDate
        }
        if let gender = snapshot.gender {
            profile.gender = gender
        }
        if let heightCm = snapshot.heightCm, heightCm > 0 {
            profile.heightCm = heightCm
        }
        if let averageSleepHours7d = snapshot.averageSleepHours7d {
            profile.averageSleepHours7d = averageSleepHours7d
            profile.sleepHoursPerDay = averageSleepHours7d
        }
        profile.restingHeartRateBpm = snapshot.restingHeartRateBpm
        profile.averageSteps7d = snapshot.averageSteps7d
        profile.averageActiveCalories7d = snapshot.averageActiveCalories7d
        profile.workoutCount14d = snapshot.recentWorkouts.count
        profile.healthKitConnected = true
        profile.lastHealthSyncAt = .now
        profile.updatedAt = .now

        if snapshot.weightKg != nil || snapshot.bodyFatPercent != nil {
            let metric = BodyMetric(
                date: .now,
                weightKg: snapshot.weightKg,
                bodyFatPercent: snapshot.bodyFatPercent,
                source: .healthKit
            )
            modelContext.insert(metric)
        }
    }

    private func importRecentWorkouts(_ workouts: [WorkoutLog]) -> Int {
        let existing = (try? modelContext.fetch(FetchDescriptor<WorkoutLog>())) ?? []
        var insertedCount = 0

        for workout in workouts where existing.contains(where: {
            $0.source == .healthKit &&
            abs($0.date.timeIntervalSince(workout.date)) < 60 &&
            $0.durationMin == workout.durationMin &&
            $0.workoutType == workout.workoutType
        }) == false {
            modelContext.insert(workout)
            insertedCount += 1
        }

        return insertedCount
    }

    private func seedProfileDraft() {
        guard let profile = activeProfile else { return }
        profileDraftNickname = profile.nickname
        profileDraftBirthDate = profile.birthDate
        profileDraftGender = profile.gender
        profileDraftHeightCm = profile.heightCm > 0 ? profile.heightCm : 170
        profileDraftGoal = profile.primaryGoal
        profileDraftCurrentWeightKg = latestMetric?.weightKg ?? 65
        profileDraftTargetWeightKg = profile.targetWeightKg.map { $0.formatted(.number.precision(.fractionLength(0...1))) } ?? ""
        profileDraftTargetBodyFat = profile.targetBodyFatPercent.map { $0.formatted(.number.precision(.fractionLength(0...1))) } ?? ""
        profileDraftTargetDate = profile.targetDate
        profileDraftActivityLevel = profile.activityLevel
        profileDraftOccupation = profile.occupation
        profileDraftCookingAbility = profile.cookingAbility
        profileDraftTrainingLevel = profile.trainingExperience
        profileDraftTrainingDays = max(profile.trainingDaysPerWeek, 1)
        profileDraftSessionDuration = max(profile.sessionDurationMin, 15)
        profileDraftSleepHours = max(profile.sleepHoursPerDay, 1)
        profileSaveHint = nil
    }

    private func saveProfileEdits() {
        guard let profile = activeProfile else { return }

        profile.nickname = profileDraftNickname.trimmingCharacters(in: .whitespacesAndNewlines)
        profile.birthDate = profileDraftBirthDate
        profile.gender = profileDraftGender
        profile.heightCm = max(100, min(240, profileDraftHeightCm))
        profile.primaryGoal = profileDraftGoal
        profile.targetWeightKg = Double(profileDraftTargetWeightKg)
        profile.targetBodyFatPercent = Double(profileDraftTargetBodyFat)
        profile.targetDate = profileDraftTargetDate
        profile.activityLevel = profileDraftActivityLevel
        profile.occupation = profileDraftOccupation
        profile.cookingAbility = profileDraftCookingAbility
        profile.trainingExperience = profileDraftTrainingLevel
        profile.trainingDaysPerWeek = max(1, min(7, profileDraftTrainingDays))
        profile.sessionDurationMin = max(15, min(240, profileDraftSessionDuration))
        profile.sleepHoursPerDay = max(1, min(16, profileDraftSleepHours))
        profile.updatedAt = .now

        upsertCurrentWeight(profileDraftCurrentWeightKg)

        do {
            try modelContext.save()
            profileSaveHint = "个人资料已保存。"
        } catch {
            profileSaveHint = "保存失败：\(error.localizedDescription)"
        }
    }

    private func upsertCurrentWeight(_ weightKg: Double) {
        guard weightKg > 0 else { return }
        if let latestMetric,
           Calendar.current.isDate(latestMetric.date, inSameDayAs: .now),
           latestMetric.source == .manual {
            latestMetric.weightKg = weightKg
            latestMetric.date = .now
        } else {
            let metric = BodyMetric(date: .now, weightKg: weightKg, source: .manual)
            modelContext.insert(metric)
        }
    }

    private func restartOnboarding() {
        guard let profile = activeProfile else { return }
        profile.resetForOnboarding()
        try? modelContext.save()
        healthSyncHint = nil
        appContainer.selectedTab = .settings
    }

    private func resetLocalData() {
        guard let profile = activeProfile else { return }
        profile.resetForOnboarding()
        deleteAll(BodyMetric.self)
        deleteAll(MealLog.self)
        deleteAll(WorkoutLog.self)
        deleteAll(HydrationLog.self)
        deleteAll(ConversationSession.self)
        deleteAll(Plan.self)
        try? modelContext.save()
        healthSyncHint = "本地资料和测试数据已重置。"
        appContainer.selectedTab = .settings
    }

    private func deleteAll<Model: PersistentModel>(_ type: Model.Type) {
        let items = (try? modelContext.fetch(FetchDescriptor<Model>())) ?? []
        for item in items {
            modelContext.delete(item)
        }
    }

    private func infoMetric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.textSecondary)
            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.spacingMD)
        .background(Color.backgroundSecondary.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: .radiusLG, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: .radiusLG, style: .continuous)
                .strokeBorder(Color.white.opacity(0.78), lineWidth: 1)
        )
    }

    private func sectionHeader(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(Color.textPrimary)
            Text(subtitle)
                .font(.footnote)
                .foregroundStyle(Color.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func infoRow(title: String, value: String) -> some View {
        HStack(alignment: .top, spacing: .spacingMD) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.textSecondary)
                .frame(width: 84, alignment: .leading)

            Text(value)
                .font(.body)
                .foregroundStyle(Color.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 6)
    }

    private func heroCapsule(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.white.opacity(0.68))
            Text(value)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
        .padding(.horizontal, .spacingMD)
        .padding(.vertical, .spacingSM)
        .background(Color.white.opacity(0.12))
        .clipShape(Capsule())
    }

    private func summaryPill(title: String, value: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.textSecondary)
            Text(value)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.textPrimary)
        }
        .padding(.horizontal, .spacingMD)
        .padding(.vertical, 10)
        .background(Color.backgroundSecondary.opacity(0.92))
        .clipShape(Capsule())
    }

    private func actionButton(
        title: String,
        subtitle: String,
        systemImage: String,
        destructive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: .spacingMD) {
                Image(systemName: systemImage)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(destructive ? Color.red.opacity(0.88) : Color.brandPrimary)
                    .frame(width: 42, height: 42)
                    .background((destructive ? Color.red.opacity(0.10) : Color.brandLight).opacity(0.95))
                    .clipShape(RoundedRectangle(cornerRadius: .radiusMD, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(destructive ? Color.red.opacity(0.88) : Color.textPrimary)
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(Color.textSecondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.textTertiary)
            }
            .padding(.spacingMD)
            .background(Color.backgroundPrimary.opacity(0.72))
            .clipShape(RoundedRectangle(cornerRadius: .radiusLG, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: .radiusLG, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.72), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func providerField(
        _ title: String,
        text: Binding<String>,
        prompt: String = "",
        privacy: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: .spacingSM) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.textSecondary)

            Group {
                if privacy {
                    SecureField(prompt.isEmpty ? title : prompt, text: text)
                } else {
                    TextField(prompt.isEmpty ? title : prompt, text: text)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .padding(.horizontal, .spacingMD)
            .padding(.vertical, 14)
            .background(Color.backgroundSecondary.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: .radiusMD, style: .continuous))
        }
    }

    private func settingsGroup<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: .spacingMD) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.textSecondary)
            VStack(alignment: .leading, spacing: .spacingMD) {
                content()
            }
            .padding(.spacingMD)
            .background(Color.backgroundPrimary.opacity(0.72))
            .clipShape(RoundedRectangle(cornerRadius: .radiusLG, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: .radiusLG, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.72), lineWidth: 1)
            )
        }
    }

    private func label(for type: ProviderType) -> String {
        switch type {
        case .kimi: "Kimi"
        case .deepseek: "DeepSeek"
        case .qwen: "Qwen"
        case .glm: "GLM"
        case .doubao: "Doubao"
        case .openai: "OpenAI"
        case .anthropic: "Anthropic"
        case .ollama: "Ollama"
        case .custom: "Custom"
        }
    }

    private func sheetTitle(for sheet: SettingsSheet) -> String {
        switch sheet {
        case .profile: "编辑资料"
        case .health: "Apple 健康"
        case .habits: "补水与提醒"
        case .sync: "数据同步"
        case .models: "模型中心"
        }
    }

    private func optionalNumber(_ value: Double?, suffix: String) -> String {
        guard let value else { return "未设置" }
        return "\(value.formatted(.number.precision(.fractionLength(1)))) \(suffix)"
    }

    private func healthValue(_ value: Double?, suffix: String, decimals: Int = 1) -> String {
        guard let value else { return "未同步" }
        return "\(value.formatted(.number.precision(.fractionLength(decimals)))) \(suffix)"
    }

    private func formattedHour(_ hour: Int) -> String {
        String(format: "%02d", max(0, min(23, hour)))
    }
}
