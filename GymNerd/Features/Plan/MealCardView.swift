// GymNerd · Plan · 饮食卡片
import SwiftUI
import SwiftData

struct MealCardView: View {
    @Environment(\.modelContext) private var modelContext
    let card: MealCard
    var editingEnabled = false
    var onDelete: (() -> Void)? = nil
    @State private var isExpanded = false
    @State private var isInlineEditing = false
    @State private var showingAlternatives = false
    @State private var showingTemporaryReplace = false
    @State private var showingDeleteAlert = false
    @State private var tempTitle = ""
    @State private var tempReason = ""

    var body: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                HStack(alignment: .top, spacing: .spacingMD) {
                    if editingEnabled {
                        Image(systemName: "line.3.horizontal")
                            .foregroundStyle(Color.textSecondary)
                            .padding(.top, 4)
                    }

                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(card.isCompleted ? Color.positive : .clear)
                        .frame(width: 3)

                    VStack(alignment: .leading, spacing: .spacingSM) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: .spacingXS) {
                                Text("\(card.mealType.displayName) · \(effectiveTitle)")
                                    .font(.system(size: 18, weight: .semibold))
                                if hasTemporaryReplacement {
                                    GNChip(title: "今日已替换", tint: Color.warning.opacity(0.15), foreground: Color.warning)
                                }
                            }
                            Spacer()
                            Menu {
                                Button("内联编辑") {
                                    isInlineEditing.toggle()
                                }
                                Button("清除临时替换", role: .destructive) {
                                    clearTemporaryReplacement()
                                }
                                if onDelete != nil {
                                    Button("删除", role: .destructive) {
                                        showingDeleteAlert = true
                                    }
                                }
                            } label: {
                                Image(systemName: "ellipsis")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(Color.textSecondary)
                            }
                            .buttonStyle(.plain)

                            Button {
                                card.isCompleted.toggle()
                                try? modelContext.save()
                            } label: {
                                Image(systemName: card.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(card.isCompleted ? Color.positive : Color.textSecondary)
                                    .font(.system(size: 22))
                            }
                            .buttonStyle(.plain)
                        }

                        if isInlineEditing {
                            TextField("餐食标题", text: Binding(
                                get: { effectiveTitle },
                                set: { newValue in
                                    if hasTemporaryReplacement {
                                        card.temporaryReplacementTitle = newValue
                                    } else {
                                        card.title = newValue
                                    }
                                    try? modelContext.save()
                                }
                            ))
                            TextField("描述", text: Binding(
                                get: { card.mealDescription },
                                set: {
                                    card.mealDescription = $0
                                    try? modelContext.save()
                                }
                            ), axis: .vertical)
                        } else {
                            Text(effectiveDescription)
                                .foregroundStyle(Color.textSecondary)
                        }

                        if isInlineEditing {
                            HStack {
                                TextField("热量", value: Binding(
                                    get: { card.targetCalories },
                                    set: {
                                        card.targetCalories = $0
                                        try? modelContext.save()
                                    }
                                ), format: .number)
                                TextField("蛋白质", value: Binding(
                                    get: { card.targetProteinG ?? 0 },
                                    set: {
                                        card.targetProteinG = $0
                                        try? modelContext.save()
                                    }
                                ), format: .number)
                            }
                            .textFieldStyle(.roundedBorder)
                        } else {
                            Text("\(Int(card.targetCalories)) kcal · 蛋白质 \(Int(card.targetProteinG ?? 0))g")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Color.textPrimary)
                        }

                        if card.tags.isEmpty == false {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: .spacingSM) {
                                    ForEach(card.tags, id: \.self) { tag in
                                        GNChip(title: tag)
                                    }
                                }
                            }
                        }
                    }
                }

                if isExpanded {
                    Divider()
                    VStack(alignment: .leading, spacing: .spacingXS) {
                        if let carbs = card.targetCarbsG, let fat = card.targetFatG {
                            Text("碳水 \(Int(carbs))g · 脂肪 \(Int(fat))g")
                                .foregroundStyle(Color.textSecondary)
                        }
                        if let linked = card.linkedMealLogId {
                            Text("已关联记录 \(linked.uuidString.prefix(6))…")
                                .font(.system(size: 12))
                                .foregroundStyle(Color.positive)
                        }
                    }
                }

                HStack {
                    Button("临时替换") {
                        tempTitle = ""
                        tempReason = ""
                        showingTemporaryReplace = true
                    }
                    .foregroundStyle(Color.brandPrimary)

                    Button("换一个 ↻") {
                        showingAlternatives = true
                    }
                    .foregroundStyle(Color.brandPrimary)
                    .disabled(card.alternatives.isEmpty)

                    Spacer()

                    Button(isExpanded ? "收起" : "详情") {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            isExpanded.toggle()
                        }
                    }
                    .foregroundStyle(Color.brandPrimary)
                }
                .font(.system(size: 15, weight: .semibold))
            }
        }
        .contentShape(Rectangle())
        .onLongPressGesture {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                isInlineEditing.toggle()
            }
        }
        .sheet(isPresented: $showingAlternatives) {
            CardAlternativesSheet(
                alternatives: card.alternatives,
                onRegenerate: regenerateAlternatives,
                onSelect: applyAlternative(_:)
            )
        }
        .alert("临时替换", isPresented: $showingTemporaryReplace) {
            TextField("今天改吃什么", text: $tempTitle)
            TextField("原因或备注", text: $tempReason)
            Button("取消", role: .cancel) {}
            Button("保存") {
                card.temporaryReplacementTitle = tempTitle
                card.temporaryReplacementReason = tempReason
                card.temporaryReplacementDate = .now
                try? modelContext.save()
            }
        } message: {
            Text("这只影响今天显示，不覆盖原始计划。")
        }
        .alert("删除这张餐卡？", isPresented: $showingDeleteAlert) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                onDelete?()
            }
        }
        .swipeActions(edge: .trailing) {
            if onDelete != nil {
                Button(role: .destructive) {
                    showingDeleteAlert = true
                } label: {
                    Label("删除", systemImage: "trash")
                }
            }
        }
    }

    private var hasTemporaryReplacement: Bool {
        guard let date = card.temporaryReplacementDate else { return false }
        return Calendar.current.isDateInToday(date) && card.temporaryReplacementTitle.isEmpty == false
    }

    private var effectiveTitle: String {
        hasTemporaryReplacement ? card.temporaryReplacementTitle : card.title
    }

    private var effectiveDescription: String {
        if hasTemporaryReplacement, card.temporaryReplacementReason.isEmpty == false {
            return "\(card.mealDescription)\n临时替换：\(card.temporaryReplacementReason)"
        }
        return card.mealDescription
    }

    private func applyAlternative(_ alternative: CardAlternative) {
        card.title = alternative.title
        card.mealDescription = alternative.reason
        if let calories = alternative.targetCalories {
            card.targetCalories = calories
        }
        try? modelContext.save()
    }

    private func regenerateAlternatives() {
        var alternatives = card.alternatives
        let seed = Int(card.targetCalories == 0 ? 480 : card.targetCalories)
        alternatives = [
            CardAlternative(title: "\(card.mealType.displayName)轻食碗", reason: "重新偏向高纤维和外卖可得性", targetCalories: Double(max(seed - 40, 250)), exercises: nil),
            CardAlternative(title: "高蛋白卷饼", reason: "更适合通勤日，准备时间更短", targetCalories: Double(seed), exercises: nil),
            CardAlternative(title: "米饭 + 瘦肉 + 时蔬", reason: "更接近标准健身餐结构", targetCalories: Double(seed + 60), exercises: nil)
        ]
        card.alternatives = alternatives
        try? modelContext.save()
    }

    private func clearTemporaryReplacement() {
        card.temporaryReplacementTitle = ""
        card.temporaryReplacementReason = ""
        card.temporaryReplacementDate = nil
        try? modelContext.save()
    }
}
