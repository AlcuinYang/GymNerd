// GymNerd · Domain · 动作替代静态库
import Foundation

struct ExerciseLibrary {
    struct ExerciseOption {
        let name: String
        let note: String?
    }

    private enum EquipmentProfile: String, CaseIterable {
        case bodyweight
        case dumbbells
        case barbell
        case commercial
    }

    static func alternatives(
        targetMuscle: String,
        availableEquipment: [Equipment],
        trainingVenue: TrainingVenue?,
        exclude: String?
    ) -> (title: String, items: [ExerciseOption]) {
        let normalizedMuscle = normalizeMuscle(targetMuscle)
        let profile = resolveProfile(availableEquipment: availableEquipment, trainingVenue: trainingVenue)
        let candidates = library[normalizedMuscle]?[profile] ?? []
        let excluded = exclude?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        let filtered = candidates.filter { option in
            excluded.isEmpty || option.name.lowercased().contains(excluded) == false
        }
        return (
            title: "\(muscleDisplayName(normalizedMuscle))替代动作（\(profileDisplayName(profile))）",
            items: Array(filtered.prefix(5))
        )
    }

    private static func resolveProfile(availableEquipment: [Equipment], trainingVenue: TrainingVenue?) -> EquipmentProfile {
        if trainingVenue == .commercial {
            return .commercial
        }
        if availableEquipment.contains(.barbell) {
            return .barbell
        }
        if availableEquipment.contains(.dumbbells) {
            return .dumbbells
        }
        return .bodyweight
    }

    private static func normalizeMuscle(_ raw: String) -> String {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "chest", "胸", "胸部":
            "chest"
        case "back", "背", "背部":
            "back"
        case "legs", "leg", "腿", "腿部", "下肢":
            "legs"
        case "shoulders", "shoulder", "肩", "肩部":
            "shoulders"
        case "arms", "arm", "手臂", "胳膊", "二头", "三头":
            "arms"
        case "core", "腹", "核心", "腹部":
            "core"
        default:
            "core"
        }
    }

    private static func muscleDisplayName(_ value: String) -> String {
        switch value {
        case "chest": "胸部"
        case "back": "背部"
        case "legs": "腿部"
        case "shoulders": "肩部"
        case "arms": "手臂"
        default: "核心"
        }
    }

    private static func profileDisplayName(_ profile: EquipmentProfile) -> String {
        switch profile {
        case .bodyweight: "徒手"
        case .dumbbells: "哑铃"
        case .barbell: "杠铃"
        case .commercial: "商业健身房"
        }
    }

    private static let library: [String: [EquipmentProfile: [ExerciseOption]]] = [
        "chest": [
            .bodyweight: [
                .init(name: "俯卧撑（标准）", note: nil),
                .init(name: "宽距俯卧撑", note: "侧重外胸"),
                .init(name: "钻石俯卧撑", note: "侧重内胸"),
                .init(name: "上斜俯卧撑", note: "降低难度"),
                .init(name: "下斜俯卧撑", note: "增加上胸刺激")
            ],
            .dumbbells: [
                .init(name: "哑铃卧推", note: nil),
                .init(name: "哑铃上斜卧推", note: "侧重上胸"),
                .init(name: "哑铃飞鸟", note: "增加拉伸感"),
                .init(name: "地板卧推", note: "居家友好"),
                .init(name: "哑铃窄距卧推", note: "兼顾肱三头")
            ],
            .barbell: [
                .init(name: "杠铃卧推", note: nil),
                .init(name: "上斜杠铃卧推", note: "侧重上胸"),
                .init(name: "窄距卧推", note: "兼顾肱三头"),
                .init(name: "暂停卧推", note: "强化底部稳定"),
                .init(name: "地板杠铃卧推", note: "减少肩部压力")
            ],
            .commercial: [
                .init(name: "坐姿胸推机", note: nil),
                .init(name: "绳索夹胸", note: "持续张力"),
                .init(name: "蝴蝶机夹胸", note: "孤立胸肌"),
                .init(name: "哑铃平板卧推", note: "自由重量替代"),
                .init(name: "双杠臂屈伸", note: "更高强度")
            ]
        ],
        "back": [
            .bodyweight: [
                .init(name: "超人挺身", note: nil),
                .init(name: "毛巾划船", note: "门框固定"),
                .init(name: "反向雪天使", note: "激活上背"),
                .init(name: "俯身Y-T-W", note: "肩胛控制"),
                .init(name: "桌下反向划船", note: "若环境允许")
            ],
            .dumbbells: [
                .init(name: "单臂哑铃划船", note: nil),
                .init(name: "俯身双哑铃划船", note: nil),
                .init(name: "哑铃罗马尼亚硬拉", note: "兼顾后链"),
                .init(name: "哑铃上拉", note: "背阔肌参与"),
                .init(name: "俯卧后束飞鸟", note: "补充上背")
            ],
            .barbell: [
                .init(name: "杠铃划船", note: nil),
                .init(name: "罗马尼亚硬拉", note: "加强后链"),
                .init(name: "潘德雷划船", note: "爆发发力"),
                .init(name: "反握杠铃划船", note: "更多下背阔"),
                .init(name: "杠铃耸肩", note: "补充斜方肌")
            ],
            .commercial: [
                .init(name: "高位下拉", note: nil),
                .init(name: "坐姿划船", note: "稳定好上手"),
                .init(name: "辅助引体向上", note: "逐步进阶"),
                .init(name: "胸托划船机", note: "减轻腰部负担"),
                .init(name: "直臂下压", note: "孤立背阔")
            ]
        ],
        "legs": [
            .bodyweight: [
                .init(name: "徒手深蹲", note: nil),
                .init(name: "保加利亚分腿蹲", note: "单侧刺激"),
                .init(name: "反向弓步", note: "更稳"),
                .init(name: "臀桥", note: "强化臀腿"),
                .init(name: "靠墙静蹲", note: "提升耐力")
            ],
            .dumbbells: [
                .init(name: "高脚杯深蹲", note: nil),
                .init(name: "哑铃罗马尼亚硬拉", note: "后侧链"),
                .init(name: "哑铃弓步走", note: "单侧稳定"),
                .init(name: "哑铃臀桥", note: "强化臀部"),
                .init(name: "登台阶", note: "功能性强")
            ],
            .barbell: [
                .init(name: "杠铃深蹲", note: nil),
                .init(name: "罗马尼亚硬拉", note: "后链"),
                .init(name: "前蹲", note: "更偏股四头"),
                .init(name: "臀推", note: "强化臀部"),
                .init(name: "杠铃箭步蹲", note: "单侧稳定")
            ],
            .commercial: [
                .init(name: "腿举机", note: nil),
                .init(name: "哈克深蹲", note: "稳定推进"),
                .init(name: "腿弯举机", note: "补充腘绳肌"),
                .init(name: "腿屈伸机", note: "补充股四头"),
                .init(name: "史密斯分腿蹲", note: "稳定单侧训练")
            ]
        ],
        "shoulders": [
            .bodyweight: [
                .init(name: "俯身 Pike Push-up", note: nil),
                .init(name: "靠墙倒立撑回归", note: "更高强度"),
                .init(name: "肩胛俯卧撑", note: "肩稳定"),
                .init(name: "俯身Y-T-W", note: "后束与稳定"),
                .init(name: "平板撑触肩", note: "核心协同")
            ],
            .dumbbells: [
                .init(name: "哑铃推举", note: nil),
                .init(name: "哑铃侧平举", note: "中束"),
                .init(name: "俯身后束飞鸟", note: "后束"),
                .init(name: "阿诺德推举", note: "综合刺激"),
                .init(name: "哑铃前平举", note: "前束")
            ],
            .barbell: [
                .init(name: "杠铃推举", note: nil),
                .init(name: "推 press", note: "更高负重"),
                .init(name: "杠铃直立划船", note: "注意肩舒适度"),
                .init(name: "杠铃耸肩", note: "斜方肌"),
                .init(name: "窄握高拉", note: "爆发力")
            ],
            .commercial: [
                .init(name: "坐姿推肩机", note: nil),
                .init(name: "绳索侧平举", note: "张力更稳"),
                .init(name: "反向飞鸟机", note: "后束"),
                .init(name: "史密斯推举", note: "稳定"),
                .init(name: "面拉", note: "肩后侧与肩袖")
            ]
        ],
        "arms": [
            .bodyweight: [
                .init(name: "钻石俯卧撑", note: "偏肱三头"),
                .init(name: "窄距俯卧撑", note: nil),
                .init(name: "反向撑椅臂屈伸", note: "注意肩部舒适"),
                .init(name: "毛巾弯举等长收缩", note: "肱二头"),
                .init(name: "平板撑肩碰触", note: "辅助上肢稳定")
            ],
            .dumbbells: [
                .init(name: "哑铃弯举", note: "肱二头"),
                .init(name: "锤式弯举", note: "肱桡肌"),
                .init(name: "过顶臂屈伸", note: "肱三头"),
                .init(name: "哑铃臂后伸", note: "肱三头"),
                .init(name: "集中弯举", note: "单侧强化")
            ],
            .barbell: [
                .init(name: "杠铃弯举", note: nil),
                .init(name: "窄握卧推", note: "肱三头"),
                .init(name: "仰卧臂屈伸", note: "肱三头"),
                .init(name: "反握杠铃弯举", note: "前臂参与"),
                .init(name: "Zottman 弯举", note: "可用杠铃变体")
            ],
            .commercial: [
                .init(name: "绳索下压", note: "肱三头"),
                .init(name: "绳索弯举", note: "持续张力"),
                .init(name: "牧师凳弯举机", note: "孤立肱二头"),
                .init(name: "双杠臂屈伸", note: "更高强度"),
                .init(name: "反握下压", note: "肱三头内侧头")
            ]
        ],
        "core": [
            .bodyweight: [
                .init(name: "平板支撑", note: nil),
                .init(name: "死虫", note: "核心稳定"),
                .init(name: "卷腹", note: "基础"),
                .init(name: "俄罗斯转体", note: "旋转能力"),
                .init(name: "登山跑", note: "动态核心")
            ],
            .dumbbells: [
                .init(name: "负重俄罗斯转体", note: nil),
                .init(name: "哑铃侧屈", note: "侧核心"),
                .init(name: "负重卷腹", note: "增加阻力"),
                .init(name: "单侧农夫走", note: "抗侧屈"),
                .init(name: "哑铃死虫", note: "稳定")
            ],
            .barbell: [
                .init(name: "杠铃滚轮", note: "高强度核心"),
                .init(name: "地雷杆旋转", note: "抗旋转"),
                .init(name: "前架静止行走", note: "核心稳定"),
                .init(name: "杠铃臀桥", note: "兼顾后链"),
                .init(name: "负重平板支撑", note: "提高难度")
            ],
            .commercial: [
                .init(name: "绳索卷腹", note: nil),
                .init(name: "悬垂举腿", note: "下腹"),
                .init(name: "罗马椅抬腿", note: "核心"),
                .init(name: "腹肌轮", note: "高强度"),
                .init(name: "Pallof Press", note: "抗旋转")
            ]
        ]
    ]
}
