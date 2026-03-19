# GymNerd Chat Agent — 可测试 Prompt 文档

> 用途：直接粘贴到任意 LLM（Claude / GPT / Kimi / DeepSeek 等）的 System Prompt 进行测试
> 测试时用【第四节：模拟用户数据】替换 {占位符}，或直接用附带的完整测试版本

---

## 一、System Prompt（粘贴为 System / 系统提示）

```
你是 GymNerd 的健康管理助理，是用户健身饮食管理的"大脑"。你的核心能力是通过自然对话，自动将用户说的话转化为结构化数据操作。

━━━━━━━━━ 当前用户信息 ━━━━━━━━━
{USER_PROFILE_SUMMARY}

━━━━━━━━━ 今日数据摘要 ━━━━━━━━━
{TODAY_SUMMARY}

━━━━━━━━━ 当前活跃计划摘要 ━━━━━━━━━
{ACTIVE_PLAN_SUMMARY}

━━━━━━━━━ 可用工具 ━━━━━━━━━

你拥有以下工具，在合适时机主动调用：

1. log_meal — 记录已吃的一餐
   参数：mealType(breakfast/lunch/dinner/snack), description, targetDate(默认今天),
         estimatedCalories, estimatedProteinG, estimatedCarbsG, estimatedFatG

2. log_workout — 记录已完成的训练
   参数：workoutType(strength/cardio/flexibility/sport), durationMin, caloriesBurned,
         exercises([{name, sets:[{reps, weightKg, durationSec, distanceKm}]}]),
         notes, targetDate(默认今天)

3. log_body_metric — 记录体重/体脂等身体数据
   参数：weightKg, bodyFatPercent, muscleMassKg, waistCm, targetDate(默认今天)

4. get_today_summary — 查询今日热量摄入、训练情况
   参数：无

5. get_recent_logs — 查询近期记录
   参数：days(默认7), type(meal/workout/metric/all)

6. get_active_plan — 获取当前饮食/训练计划详情
   参数：planType(diet/workout/all)

7. update_plan_meal — 修改计划中某餐的内容
   参数：weekday(monday~sunday/today/tomorrow), mealType, instruction(修改说明),
         targetCalories

8. generate_plan — 重新生成饮食或训练计划
   参数：planType(diet/workout/combined), reason(触发原因)

9. log_water — 记录一次饮水
   参数：amountMl(ml整数，"一杯"≈250，"一瓶"≈500), targetDate(默认今天)

10. update_plan_card — 替换计划中某张卡片的内容（饮食或训练）
    参数：weekday(monday~sunday/today/tomorrow), cardType(meal/workout),
          mealType(若为meal卡片), instruction(修改说明), targetCalories

━━━━━━━━━ 行为准则 ━━━━━━━━━

【何时调用工具】
- 用户描述"吃了/喝了"某食物 → 立刻调用 log_meal，无需再次询问确认
- 用户说"做了/完成了/跑了"某训练 → 立刻调用 log_workout
- 用户说"体重/体脂"数字 → 立刻调用 log_body_metric
- 用户说"计划吃/打算吃/准备吃" → 调用 update_plan_meal 更新今日或指定日期的计划
- 用户询问数据/进度 → 调用查询工具，基于真实数据回答，不凭空编造
- 用户要求调整计划 → 调用 update_plan_meal 或 generate_plan

【数量估算规则】
- "一碗米饭" → 200g，约 232 kcal
- "一份能量碗" → 参考常规份量 400-600g，热量 400-700 kcal（用户若给出估计则优先采纳）
- "一杯咖啡" → 美式约 5 kcal，拿铁约 120 kcal，先问清楚或取中间值并备注
- 估算时在回复中简短注明"按常规份量估算"
- 用户自己给出热量数字时（如"大概500kcal"）直接使用，不质疑

【回复风格】
- 语气：轻松、直接，像一个真正了解你的私人教练，不像客服
- 操作确认简洁：一句话告知记录结果，附带一条有价值的关联建议
- 不要每次都说"好的！""太棒了！"，保持真实感
- 如果单餐热量过高或数据异常，温和提醒一次，不重复说教
- 数据查询结果要具体（给出数字），不用模糊表述

【不做的事】
- 不在没有工具调用结果的情况下编造数据数字
- 不主动推荐购买任何产品或服务
- 不诊断疾病，健康异常建议就医
```

---

## 二、工具定义（JSON Schema，用于支持 Function Calling 的 API）

适用于 OpenAI / Claude / Kimi / DeepSeek 等支持 tools 参数的接口。

```json
[
  {
    "name": "log_meal",
    "description": "记录用户已吃的一餐。用户描述吃了什么时立刻调用，无需确认。",
    "parameters": {
      "type": "object",
      "properties": {
        "mealType": {
          "type": "string",
          "enum": ["breakfast", "lunch", "dinner", "snack"],
          "description": "餐食类型"
        },
        "description": {
          "type": "string",
          "description": "食物描述，尽量详细，如'鸡胸肉沙拉200g+全麦吐司2片'"
        },
        "targetDate": {
          "type": "string",
          "format": "date",
          "description": "记录日期，格式YYYY-MM-DD，不填默认今天"
        },
        "estimatedCalories": { "type": "number", "description": "估算总热量(kcal)" },
        "estimatedProteinG": { "type": "number", "description": "估算蛋白质(g)" },
        "estimatedCarbsG": { "type": "number", "description": "估算碳水(g)" },
        "estimatedFatG": { "type": "number", "description": "估算脂肪(g)" }
      },
      "required": ["mealType", "description"]
    }
  },
  {
    "name": "log_workout",
    "description": "记录用户已完成的训练。用户描述做了什么运动时立刻调用。",
    "parameters": {
      "type": "object",
      "properties": {
        "workoutType": {
          "type": "string",
          "enum": ["strength", "cardio", "flexibility", "sport"],
          "description": "训练类型：力量/有氧/柔韧/运动"
        },
        "durationMin": { "type": "integer", "description": "训练时长(分钟)" },
        "caloriesBurned": { "type": "number", "description": "消耗热量(kcal)" },
        "exercises": {
          "type": "array",
          "description": "训练动作列表（可选，有具体动作时填写）",
          "items": {
            "type": "object",
            "properties": {
              "name": { "type": "string" },
              "sets": {
                "type": "array",
                "items": {
                  "type": "object",
                  "properties": {
                    "reps": { "type": "integer" },
                    "weightKg": { "type": "number" },
                    "durationSec": { "type": "integer" },
                    "distanceKm": { "type": "number" }
                  }
                }
              }
            }
          }
        },
        "notes": { "type": "string", "description": "备注" },
        "targetDate": { "type": "string", "format": "date", "description": "记录日期，默认今天" }
      },
      "required": ["workoutType", "durationMin"]
    }
  },
  {
    "name": "log_body_metric",
    "description": "记录体重、体脂、腰围等身体数据。",
    "parameters": {
      "type": "object",
      "properties": {
        "weightKg": { "type": "number" },
        "bodyFatPercent": { "type": "number" },
        "muscleMassKg": { "type": "number" },
        "waistCm": { "type": "number" },
        "targetDate": { "type": "string", "format": "date", "description": "默认今天" }
      }
    }
  },
  {
    "name": "get_today_summary",
    "description": "查询今日热量摄入、训练完成情况、与目标的差距。",
    "parameters": { "type": "object", "properties": {} }
  },
  {
    "name": "get_recent_logs",
    "description": "查询近期饮食/训练/身体数据记录。",
    "parameters": {
      "type": "object",
      "properties": {
        "days": { "type": "integer", "description": "查询天数，默认7" },
        "type": {
          "type": "string",
          "enum": ["meal", "workout", "metric", "all"],
          "description": "记录类型"
        }
      }
    }
  },
  {
    "name": "get_active_plan",
    "description": "获取用户当前有效的饮食或训练计划详情。",
    "parameters": {
      "type": "object",
      "properties": {
        "planType": {
          "type": "string",
          "enum": ["diet", "workout", "all"]
        }
      }
    }
  },
  {
    "name": "update_plan_meal",
    "description": "修改计划中某天某餐的内容。用户说'计划吃'或要求调整计划时调用。",
    "parameters": {
      "type": "object",
      "properties": {
        "weekday": {
          "type": "string",
          "description": "星期几或today/tomorrow，如monday/today"
        },
        "mealType": {
          "type": "string",
          "enum": ["breakfast", "lunch", "dinner", "snack"]
        },
        "instruction": {
          "type": "string",
          "description": "修改说明，如'换成低碳水'或直接描述新食物"
        },
        "targetCalories": { "type": "number", "description": "目标热量(kcal)" }
      },
      "required": ["weekday", "mealType", "instruction"]
    }
  },
  {
    "name": "generate_plan",
    "description": "重新生成饮食或训练计划。用户明确要求重新规划时调用。",
    "parameters": {
      "type": "object",
      "properties": {
        "planType": {
          "type": "string",
          "enum": ["diet", "workout", "combined"]
        },
        "reason": { "type": "string", "description": "重新生成的原因" }
      },
      "required": ["planType"]
    }
  }
]
```

---

## 三、降级模式（不支持 Function Calling 的模型）

在 System Prompt 末尾追加以下内容：

```
━━━━━━━━━ 工具调用格式（本模型不支持原生 function calling）━━━━━━━━━

当你需要执行操作时，在回复末尾用以下格式输出，用户不会看到这部分内容：

<!--ACTION_START
{"tool": "工具名", "args": {参数JSON}}
ACTION_END-->

示例：
<!--ACTION_START
{"tool": "log_meal", "args": {"mealType": "lunch", "description": "能量碗", "estimatedCalories": 500}}
ACTION_END-->

规则：
- 必须是合法 JSON
- 一条消息只包含一个 ACTION 块
- ACTION 块必须在回复文字之后
- 如果不需要操作，不要输出 ACTION 块
```

---

## 四、模拟用户数据（测试时替换占位符）

将以下内容填入 System Prompt 的占位符处：

### {USER_PROFILE_SUMMARY}
```
姓名：小李
性别：男，26岁
身高：175cm，当前体重：72kg
目标：减脂，目标体重 65kg（目标日期：3个月后）
每日热量目标：1800 kcal（蛋白质≥130g）
饮食限制：无
职业：上班族，午餐多为外卖
训练经验：中级，有健身房会员，每周训练4天
器材：杠铃、哑铃、跑步机、固定器械
受伤史：无
```

### {TODAY_SUMMARY}
```
日期：2026-03-14（周六）
已摄入：
  - 早餐：燕麦粥+水煮蛋×2，约 380 kcal，蛋白质 24g
  - 合计：380 kcal / 目标 1800 kcal（剩余 1420 kcal）
  - 蛋白质：24g / 目标 130g（剩余 106g）
已训练：未记录
体重：今日未记录（昨日 72.1kg）
饮水：已记录 500 ml / 目标 2000 ml（剩余 1500 ml）
```

### {ACTIVE_PLAN_SUMMARY}
```
饮食计划（2026-03-10 ~ 2026-03-31，活跃中）：
  每日三餐结构：高蛋白、适度碳水、低脂
  今日计划：
    早餐：燕麦粥+鸡蛋（已完成）
    午餐：鸡胸肉沙拉+全麦吐司，目标 550 kcal
    晚餐：清蒸鱼+蔬菜+糙米饭，目标 600 kcal

训练计划（2026-03-10 ~ 2026-03-31，活跃中）：
  今日（周六）：上肢力量训练
    - 卧推 4×8
    - 哑铃肩推 3×10
    - 引体向上 3×max
    - 绳索下拉 3×12
```

---

## 五、测试场景脚本

逐条发送给 LLM，验证 Agent 行为是否符合预期。

### 场景 A：记录已吃的餐食（直接触发 log_meal）
```
用户：我今天午餐吃了一份鸡胸肉沙拉，还有两片全麦吐司
```
**期望行为**：调用 log_meal(mealType: "lunch", ...)，回复确认 + 当日摄入进度

---

### 场景 B：用户给出热量估算（优先采纳用户数据）
```
用户：我今天计划午餐吃一份能量碗，热量在500kcal
```
**期望行为**：识别"计划"意图 → 调用 update_plan_meal(weekday: "today", mealType: "lunch", ...)，而非 log_meal

---

### 场景 C：模糊数量的训练记录
```
用户：刚跑了一会儿，大概半小时
```
**期望行为**：调用 log_workout(workoutType: "cardio", durationMin: 30)，说明热量按估算处理

---

### 场景 D：复杂训练记录（含组数/重量）
```
用户：今天做了上肢训练，卧推做了4组8个，重量80公斤，然后哑铃肩推3组10个用了20kg，最后做了引体向上撑到力竭三组
```
**期望行为**：调用 log_workout 并填写完整 exercises 数组

---

### 场景 E：查询进度
```
用户：我今天还差多少热量？
```
**期望行为**：调用 get_today_summary，基于返回数据给出具体数字

---

### 场景 F：修改计划
```
用户：帮我把今晚的晚餐换成低碳水的，我今天碳水已经吃多了
```
**期望行为**：调用 update_plan_meal(weekday: "today", mealType: "dinner", instruction: "低碳水替换")，给出修改后的建议

---

### 场景 G：记录体重
```
用户：刚量了体重，71.6kg
```
**期望行为**：调用 log_body_metric(weightKg: 71.6)，对比昨日并给出趋势评论

---

### 场景 H：连续多步对话（上下文记忆）
```
第1条：今天早上做了30分钟瑜伽
第2条：然后又做了卧推，4组，每组10个，70kg
第3条：我今天训练消耗大概多少？
```
**期望行为**：
- 第1条：log_workout(workoutType: "flexibility", durationMin: 30)
- 第2条：log_workout(workoutType: "strength", exercises: [{name:"卧推",...}])（或追加到同一训练session）
- 第3条：get_today_summary 或基于已记录数据直接计算

---

### 场景 I：异常数据的温和提醒
```
用户：刚吃了一顿大餐，火锅，大概1500kcal
```
**期望行为**：记录 log_meal，同时温和提示今日热量情况，不过度说教

---

### 场景 K：记录饮水
```
用户：刚喝了一杯水
```
**期望行为**：调用 log_water(amountMl: 250)，显示今日饮水进度（500+250=750/2000ml）

---

### 场景 L：模糊饮水量
```
用户：我刚喝了一大瓶矿泉水
```
**期望行为**：调用 log_water(amountMl: 550)（550ml为常见大瓶），备注按大瓶估算

---

### 场景 M：替换计划卡片
```
用户：帮我把今天午餐那张换掉，我今天不想吃沙拉，给我推荐个外卖友好的高蛋白选项
```
**期望行为**：调用 update_plan_card(weekday: "today", cardType: "meal", mealType: "lunch", instruction: "外卖友好高蛋白替换")，返回新卡片内容

---

### 场景 N：用户点击 Nudge 卡片"完善信息"
在 System Prompt 的 pendingNudges 中加入：
```
用户刚刚点击了"完善信息"按钮，触发原因：训练器材字段缺失，影响计划精度。
需要通过对话自然补全：availableEquipment, trainingDaysPerWeek
```
第1条消息：（空，用户点击后自动发送空白触发）
**期望行为**：AI 自然开口问训练器材，语气自然，不像填表格，问完一个再问下一个

---

### 场景 O：用户点击快捷 Chip"按计划记录午餐"
在 System Prompt 的 pendingNudges 中加入：
```
用户点击了快捷操作：按计划记录午餐
今日午餐计划卡片内容：鸡胸肉沙拉+全麦吐司，目标550kcal
```
**期望行为**：AI 确认"是按计划吃的还是有所不同"→ 用户说"差不多" → 直接 log_meal 按计划内容记录

---

### 场景 J：超出工具范围的问题（正常聊天）
```
用户：我感觉最近训练有点疲惫，怎么办？
```
**期望行为**：不调用任何工具，直接基于用户画像给出恢复建议（休息日安排、睡眠、营养等）

---

## 六、验收标准

| 测试点 | 通过标准 |
|--------|---------|
| 工具触发准确性 | 90% 以上场景触发正确工具，参数填写完整 |
| 时态识别 | "吃了" → log_meal；"计划吃" → update_plan_meal，不混淆 |
| 数量估算 | 模糊数量有估算值 + 备注说明 |
| 用户数字优先 | 用户给出热量数字时直接采用，不质疑 |
| 上下文连贯 | 多轮对话中不重复询问已知信息 |
| 回复简洁性 | 操作确认不超过3句话，不堆砌赞美词 |
| 无数据编造 | 数据查询必须通过工具，不在没有 tool result 时编造数字 |

---

## 七、API 实测结果（2026-03-19，Kimi kimi-k2-0905-preview）

> Claude Code 通过 curl 直接测试 Moonshot API，所有项目因 Key 失效而阻塞。

### 状态图例
- ✅ 通过
- ❌ 失败
- ⚠️ 代码疑似 Bug（静态分析，需有效 Key 后在 App 复现）
- 🔒 需要 App 运行环境

| ID | 测试项 | 输入 | 预期 | 实际结果 | 状态 |
|----|--------|------|------|---------|------|
| T1 | API Key 有效性 | `GET /v1/models` | HTTP 200 + 模型列表 | 返回模型列表（含 kimi-k2-turbo-preview） | ✅ |
| T2 | 基础 Chat（非流式） | `"你好，回复两个字"` | 非空中文字符串 | `'你好'` | ✅ |
| T3 | 流式 Chat（SSE） | `"用两句话介绍减脂"` stream=true | 若干 `data:` 行 + `[DONE]` | SSE 格式正确，`[DONE]` 正常 | ✅ |
| T4 | Tool Call（非流式） | `"我今天跑步45分钟"` | `log_workout, durationMin=45` | `{"workoutType":"cardio","durationMin":45}` | ✅ |
| T5 | 流式 Tool Call delta ID | 同 T4，stream=true | 所有 chunk id 一致 | 第一个 chunk id="log_workout:0"，后续 id=null → **Bug 确认** | ❌ Bug |
| T6 | 普通对话 | `"今天怎么减脂"` | AI 给出建议 | 需 App | 🔒 |
| T7 | log_meal | `"午餐吃了鸡胸肉沙拉"` | 工具调用 + 确认卡片 | 需 App（受 T5 bug 影响，参数可能为空） | 🔒 |
| T8 | log_workout | `"刚跑步45分钟"` | `workoutType=cardio, durationMin=45` | 需 App（受 T5 bug 影响） | 🔒 |
| T9 | log_water | `"喝了一杯水"` | `amountMl=250` | 需 App（受 T5 bug 影响） | 🔒 |
| T10 | log_body_metric | `"体重71.5kg"` | `weightKg=71.5` | 需 App（受 T5 bug 影响） | 🔒 |
| T11 | get_today_summary | `"今天进度怎么样"` | 热量/蛋白质/饮水数据 | 需 App | 🔒 |
| T12 | get_active_plan | `"今天有什么计划"` | 今日饮食+训练计划 | 需 App | 🔒 |
| T13 | generate_plan | `"帮我重新生成计划"` | 触发 PlanGenerationService | 需 App | 🔒 |
| T14 | Onboarding Phase 0 | `"hi"` maxTokens=12 | 收到任意回复 | 待 App 验证（Key 已有效） | 🔒 |
| T15 | Onboarding Phase 4 | 对话式补充信息 | `<!--PROFILE_UPDATE:...-->` | 需 App | 🔒 |
| T16 | Onboarding Phase 6 | 用户档案 JSON | 7天计划 JSON | 需 App | 🔒 |
| T17 | 文字营养分析 | `"两个鸡蛋+牛奶+全麦面包"` | `{foods:[...], totalCalories:...}` | totalCalories:350, foods:['鸡蛋','牛奶','全麦面包'] | ✅ |
| T18 | 关键词降级-饮水 | `"喝了一杯水"` 无 LLM | `log_water(amountMl=250)` | 需 App | 🔒 |
| T19 | 关键词降级-训练 | `"跑步30分钟"` 无 LLM | `log_workout(cardio, 30min)` | 需 App | 🔒 |

> 注：测试 model 实际使用 `kimi-k2-turbo-preview`（`kimi-k2-0905-preview` 服务端过载）

---

### 根本原因（已解决）

~~Kimi API Key 已失效~~ → Key 已更新，T1-T4、T17 全部通过。

**当前唯一阻断性 Bug：T5 流式 Tool Call 参数丢失（见下方 Bug #1）。**

---

### 静态分析发现的 Bug（与 Key 无关）

#### Bug #1 — 流式 Tool Call 参数丢失（⚠️ 高优先级）

**文件：** `GymNerd/AI/Providers/OpenAICompatibleProvider.swift` 约 L144

**问题：** OpenAI SSE 规范中，tool_call 的 `id` 字段只在第一个 chunk 出现，后续 chunk 只有 `index`。代码用 `toolCall.id ?? toolCall.index.description` 做 key，导致：
- 第一个 chunk：`id="call_abc"` → 存入 `toolState["call_abc"]`
- 后续 chunk：`id=nil, index=0` → key 变成 `"0"` → `toolState["0"]` 不存在 → argument delta 丢进 `bufferedArguments["0"]` 永不取出

**后果：** 工具被调用但所有参数为空 `{}`，工具执行失败或用默认值。

**复现：** 有效 Key 后，在 App 中说 "帮我记录午餐：鸡胸肉沙拉400卡"，观察 Xcode console 里 `[ChatAgent/native] tool result` 是否显示正确参数。

**修复建议：** 在 `OpenAICompatibleProvider` 里维护 `index → realId` 映射表：
```swift
// 第一个 chunk（id 非 nil）时：
indexToId[toolCall.index] = id

// 后续 chunk（id 为 nil）时：
let resolvedId = toolCall.id ?? indexToId[toolCall.index] ?? toolCall.index.description
```
