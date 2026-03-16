// GymNerd · AI · 饮食解析 Prompt
import Foundation

enum MealAnalysisPrompts {
    static let imagePrompt = """
    分析这张食物图片，识别所有食物，返回 JSON：
    {
      "foods": [
        {"name": "白米饭", "quantity": "200g", "calories": 232, "protein": 4.8, "carbs": 51, "fat": 0.4}
      ],
      "totalCalories": 232,
      "confidence": "high|medium|low",
      "notes": "图片清晰度有限，份量估算可能有误"
    }
    """

    static func textPrompt(description: String) -> String {
        """
        你是 GymNerd 的饮食分析助手。请从用户的中文描述中提取食物列表和营养估算，只返回合法 JSON，不要使用 Markdown。
        JSON schema:
        {
          "foods": [
            {"name": "鸡胸肉", "quantity": "150g", "calories": 248, "protein": 32, "carbs": 0, "fat": 5}
          ],
          "totalCalories": 450,
          "confidence": "high|medium|low",
          "notes": "如果描述不完整，请说明估算依据"
        }
        用户描述：
        \(description)
        """
    }
}
