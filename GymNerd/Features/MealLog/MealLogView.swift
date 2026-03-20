// GymNerd · MealLog · 饮食记录
import SwiftUI
import SwiftData
import PhotosUI

struct MealLogView: View {
    enum EntryMode: String, CaseIterable, Identifiable {
        case photo
        case text
        case manual

        var id: String { rawValue }
        var title: String {
            switch self {
            case .photo: "拍照识别"
            case .text: "文字描述"
            case .manual: "手动录入"
            }
        }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appContainer: AppContainer
    @State private var entryMode: EntryMode = .manual
    @State private var mealType: MealType = .lunch
    @State private var descriptionText = ""
    @State private var caloriesText = ""
    @State private var proteinText = ""
    @State private var carbsText = ""
    @State private var fatText = ""
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var selectedPhotoData: Data?
    @State private var foods: [FoodItem] = []
    @State private var isAnalyzing = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("录入方式") {
                    Picker("方式", selection: $entryMode) {
                        ForEach(EntryMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                if entryMode == .photo {
                    Section("食物照片") {
                        PhotosPicker(selection: $selectedPhoto, matching: .images) {
                            Label(selectedPhotoData == nil ? "选择照片" : "重新选择照片", systemImage: "photo")
                        }
                        if let selectedPhotoData {
                            Text("已载入图片，大小 \(selectedPhotoData.count / 1024) KB")
                                .font(.footnote)
                                .foregroundStyle(Color.textSecondary)
                        }
                        Button(isAnalyzing ? "识别中…" : "开始识别") {
                            Task { await analyzePhoto() }
                        }
                        .disabled(selectedPhotoData == nil || isAnalyzing)
                    }
                }

                if entryMode == .text {
                    Section("文字描述") {
                        TextField("例如：午餐吃了鸡胸肉能量碗和一杯酸奶", text: $descriptionText, axis: .vertical)
                        Button(isAnalyzing ? "解析中…" : "智能解析") {
                            Task { await analyzeText() }
                        }
                        .disabled(descriptionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isAnalyzing)
                    }
                }

                Section("基本信息") {
                    Picker("餐次", selection: $mealType) {
                        ForEach(MealType.allCases, id: \.self) { type in
                            Text(type.displayName).tag(type)
                        }
                    }
                    TextField("描述", text: $descriptionText, axis: .vertical)
                }

                Section("营养估算") {
                    TextField("热量 kcal", text: $caloriesText).keyboardType(.decimalPad)
                    TextField("蛋白质 g", text: $proteinText).keyboardType(.decimalPad)
                    TextField("碳水 g", text: $carbsText).keyboardType(.decimalPad)
                    TextField("脂肪 g", text: $fatText).keyboardType(.decimalPad)
                }

                if foods.isEmpty == false {
                    Section("识别结果") {
                        ForEach(Array(foods.enumerated()), id: \.offset) { _, food in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(food.name)
                                Text("\(food.quantity) · \(Int(food.calories ?? 0)) kcal")
                                    .font(.footnote)
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(Color.negative)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("记录饮食")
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
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") { saveMeal() }
                }
            }
            .task(id: selectedPhoto) {
                if let selectedPhoto {
                    selectedPhotoData = try? await selectedPhoto.loadTransferable(type: Data.self)
                }
            }
        }
    }

    @MainActor
    private func analyzeText() async {
        await analyze(prompt: MealAnalysisPrompts.textPrompt(description: descriptionText), isImage: false)
    }

    @MainActor
    private func analyzePhoto() async {
        await analyze(prompt: MealAnalysisPrompts.imagePrompt, isImage: true)
    }

    @MainActor
    private func analyze(prompt: String, isImage: Bool) async {
        isAnalyzing = true
        errorMessage = nil
        defer { isAnalyzing = false }

        do {
            let raw: String
            if isImage {
                guard let selectedPhotoData else { return }
                raw = try await appContainer.llmRouter.analyzeImage(selectedPhotoData, prompt: prompt)
            } else if let provider = appContainer.llmRouter.primaryProvider {
                var output = ""
                for try await event in provider.chat(messages: [
                    .init(role: .system, content: prompt),
                    .init(role: .user, content: descriptionText)
                ], config: ChatConfig()) {
                    switch event {
                    case .text(let text): output += text
                    case .toolCall, .toolCallDelta, .done: break
                    }
                }
                raw = output
            } else {
                applyFallbackAnalysis(from: descriptionText)
                return
            }
            applyAnalysis(raw)
        } catch {
            errorMessage = "识别失败：\(error.localizedDescription)"
            if isImage == false {
                applyFallbackAnalysis(from: descriptionText)
            }
        }
    }

    @MainActor
    private func applyAnalysis(_ raw: String) {
        guard
            let data = raw.data(using: .utf8),
            let response = try? JSONDecoder().decode(MealAnalysisResponse.self, from: data)
        else {
            errorMessage = "模型返回不是有效 JSON，已保留手动编辑模式。"
            return
        }
        foods = response.foods
        caloriesText = response.totalCalories.map { String(Int($0)) } ?? caloriesText
        proteinText = numericString(response.foods.compactMap(\.protein).reduce(0, +))
        carbsText = numericString(response.foods.compactMap(\.carbs).reduce(0, +))
        fatText = numericString(response.foods.compactMap(\.fat).reduce(0, +))
        if descriptionText.isEmpty {
            descriptionText = response.foods.map(\.name).joined(separator: "、")
        }
    }

    @MainActor
    private func applyFallbackAnalysis(from text: String) {
        let estimatedCalories = Double(text.filter(\.isNumber)) ?? 450
        foods = [FoodItem(name: text.isEmpty ? "未命名餐食" : text, quantity: "1 份", calories: estimatedCalories, protein: 25, carbs: 45, fat: 15)]
        caloriesText = numericString(estimatedCalories)
        proteinText = "25"
        carbsText = "45"
        fatText = "15"
    }

    private func saveMeal() {
        let log = MealLog(
            date: .now,
            mealType: mealType,
            mealDescription: descriptionText,
            imageData: selectedPhotoData,
            parsedFoods: foods,
            totalCalories: Double(caloriesText),
            proteinG: Double(proteinText),
            carbsG: Double(carbsText),
            fatG: Double(fatText),
            aiAnalysisRaw: foods.isEmpty ? "" : descriptionText,
            source: entryMode == .photo ? .photo : (entryMode == .text ? .chat : .manual)
        )
        modelContext.insert(log)
        try? modelContext.save()

        if let calories = log.totalCalories {
            Task {
                try? await HealthKitService().writeDietaryCalories(calories, date: log.date)
            }
        }
        dismiss()
    }

    private func numericString(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }
}

private struct MealAnalysisResponse: Codable {
    var foods: [FoodItem]
    var totalCalories: Double?
    var confidence: String?
    var notes: String?
}
