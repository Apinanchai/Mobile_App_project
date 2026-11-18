import '../services/api.dart';

/// สูตรของฉัน (cache ของ GET /api/profile/recipes)
class PublishedRecipeStore {
  PublishedRecipeStore._();

  static List<Map<String, String>> recipes = [];

  static Future<List<Map<String, String>>> load() async {
    recipes = await RecipeApi.mine();
    return recipes;
  }
}
