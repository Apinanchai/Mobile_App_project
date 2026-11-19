import 'dart:typed_data';

import 'api_client.dart';
import 'recipe_mapper.dart';
import 'session.dart';

export 'api_client.dart' show ApiException, ApiClient, ApiConfig;
export 'lookups.dart';
export 'recipe_mapper.dart';
export 'session.dart';

typedef Json = Map<String, dynamic>;

/// ผลลัพธ์แบบแบ่งหน้า: { data: [...], pagination: { page, limit, total, totalPages } }
class Paged<T> {
  final List<T> items;
  final int total;
  final int totalPages;
  final Json raw;
  const Paged(this.items, this.total, this.totalPages, this.raw);
}

Paged<T> _paged<T>(dynamic res, T Function(Json) convert) {
  final body = res as Json;
  final p = (body['pagination'] as Json?) ?? const {};
  final list = [for (final e in body['data'] as List) convert(e as Json)];
  return Paged(
    list,
    (p['total'] as num?)?.toInt() ?? list.length,
    (p['totalPages'] as num?)?.toInt() ?? 1,
    body,
  );
}

/// โหลดทุกหน้า (backend ให้หน้าละไม่เกิน 50)
Future<List<T>> _all<T>(
  Future<Paged<T>> Function(int page) fetch, {
  int maxPages = 40,
}) async {
  final out = <T>[];
  for (var page = 1; page <= maxPages; page++) {
    final p = await fetch(page);
    out.addAll(p.items);
    if (page >= p.totalPages) break;
  }
  return out;
}

// ───────────────────────── สูตรอาหาร ─────────────────────────
class RecipeApi {
  RecipeApi._();

  /// GET /api/recipes — ค้นหา/กรอง (ค้นจากชื่อสูตร + วัตถุดิบ)
  /// sort: latest | relevance | cost | cost_desc | time | time_desc | popular
  static Future<Paged<Map<String, String>>> list({
    String? q,
    int? categoryId,
    List<int>? equipmentIds,
    num? maxCost,
    int? maxTime,
    bool? easy,
    String? sort,
    int page = 1,
    int limit = 50,
  }) async {
    final res = await ApiClient.get('/recipes', query: {
      'q': q,
      'category': categoryId,
      'equipment': equipmentIds,
      'maxCost': maxCost,
      'maxTime': maxTime,
      'easy': easy == true ? 'true' : null,
      'sort': sort,
      'page': page,
      'limit': limit,
    });
    return _paged(res, RecipeMapper.toMap);
  }

  /// ทุกสูตรที่ตรงเงื่อนไข (โหลดต่อหลายหน้าให้เอง)
  static Future<List<Map<String, String>>> listAll({
    String? q,
    int? categoryId,
    List<int>? equipmentIds,
    num? maxCost,
    int? maxTime,
    String? sort,
  }) =>
      _all((page) => list(
            q: q,
            categoryId: categoryId,
            equipmentIds: equipmentIds,
            maxCost: maxCost,
            maxTime: maxTime,
            sort: sort,
            page: page,
          ));

  /// GET /api/recipes/:id — รวมวัตถุดิบ + ขั้นตอน
  static Future<Map<String, String>> get(int id) async {
    final res = await ApiClient.get('/recipes/$id');
    return RecipeMapper.toMap(res['data'] as Json);
  }

  /// POST /api/recipes → สูตรที่สร้างแล้ว
  static Future<Map<String, String>> create(Json payload) async {
    final res = await ApiClient.post('/recipes', body: payload);
    return RecipeMapper.toMap(res['data'] as Json);
  }

  /// PUT /api/recipes/:id (เจ้าของเท่านั้น)
  static Future<Map<String, String>> update(int id, Json payload) async {
    final res = await ApiClient.put('/recipes/$id', body: payload);
    return RecipeMapper.toMap(res['data'] as Json);
  }

  /// DELETE /api/recipes/:id (เจ้าของเท่านั้น)
  static Future<void> delete(int id) => ApiClient.delete('/recipes/$id');

  /// POST /api/recipes/:id/image (JPG/PNG ≤ 5MB) → imageUrl ใหม่
  static Future<String> uploadImage(int id, Uint8List bytes) async {
    final res = await ApiClient.upload('/recipes/$id/image', bytes);
    return '${(res['data'] as Json)['imageUrl']}';
  }

  /// DELETE /api/recipes/:id/image
  static Future<void> removeImage(int id) => ApiClient.delete('/recipes/$id/image');

  /// GET /api/profile/recipes — สูตรของฉัน
  static Future<List<Map<String, String>>> mine() => _all((page) async =>
      _paged(await ApiClient.get('/profile/recipes', query: {'page': page, 'limit': 50}),
          RecipeMapper.toMap));
}

// ───────────────────────── บันทึกสูตรโปรด ─────────────────────────
class FavoriteApi {
  FavoriteApi._();

  static Future<List<Map<String, String>>> list() => _all((page) async =>
      _paged(await ApiClient.get('/favorites', query: {'page': page, 'limit': 50}),
          RecipeMapper.toMap));

  static Future<void> add(int recipeId) => ApiClient.put('/favorites/$recipeId');

  static Future<void> remove(int recipeId) => ApiClient.delete('/favorites/$recipeId');
}

// ───────────────────────── ถูกใจ + ความคิดเห็น ─────────────────────────
class SocialApi {
  SocialApi._();

  /// คืน { recipeId, isLiked, likeCount }
  static Future<Json> setRecipeLike(int recipeId, bool like) async {
    final res = like
        ? await ApiClient.put('/recipes/$recipeId/like')
        : await ApiClient.delete('/recipes/$recipeId/like');
    return res['data'] as Json;
  }

  /// GET /api/recipes/:id/comments — เป็นต้นไม้ (replies ซ้อนกัน)
  static Future<List<Json>> comments(int recipeId) async {
    final res = await ApiClient.get('/recipes/$recipeId/comments');
    return [for (final c in res['data'] as List) c as Json];
  }

  /// POST /api/recipes/:id/comments — parentId = คอมเมนต์ที่ตอบกลับ
  static Future<Json> addComment(int recipeId, String text, {int? parentId}) async {
    final res = await ApiClient.post('/recipes/$recipeId/comments', body: {
      'text': text,
      if (parentId != null) 'parentId': parentId,
    });
    return res['data'] as Json;
  }

  static Future<Json> editComment(int commentId, String text) async {
    final res = await ApiClient.patch('/comments/$commentId', body: {'text': text});
    return res['data'] as Json;
  }

  /// DELETE /api/comments/:id — reason (ไม่บังคับ) ใช้ตอน Admin ลบคอมเมนต์ของคนอื่น
  /// เจ้าของคอมเมนต์จะเห็นเหตุผลนี้ในการแจ้งเตือน
  static Future<void> deleteComment(int commentId, {String? reason}) async {
    final r = reason?.trim() ?? '';
    await ApiClient.delete(
      '/comments/$commentId',
      body: r.isEmpty ? null : {'reason': r},
    );
  }

  static Future<Json> setCommentLike(int commentId, bool like) async {
    final res = like
        ? await ApiClient.put('/comments/$commentId/like')
        : await ApiClient.delete('/comments/$commentId/like');
    return res['data'] as Json;
  }
}

// ───────────────────────── แจ้งปัญหา ─────────────────────────
class ReportApi {
  ReportApi._();

  static Future<Json> create({
    required String category,
    required String detail,
    String? subject,
    int? recipeId,
    int? commentId,
    int? reportedUserId,
  }) async {
    final res = await ApiClient.post('/reports', body: {
      'category': category,
      'detail': detail,
      if (subject != null && subject.isNotEmpty) 'subject': subject,
      if (recipeId != null) 'recipeId': recipeId,
      if (commentId != null) 'commentId': commentId,
      if (reportedUserId != null) 'reportedUserId': reportedUserId,
    });
    return res['data'] as Json;
  }

  static Future<List<Json>> mine() => _all((page) async =>
      _paged(await ApiClient.get('/reports/mine', query: {'page': page, 'limit': 50}), (j) => j));
}

// ───────────────────────── โปรไฟล์ ─────────────────────────
class ProfileApi {
  ProfileApi._();

  /// GET /api/profile → { user, stats: { recipeCount, favoriteCount } }
  static Future<Json> get() async {
    final res = await ApiClient.get('/profile');
    final data = res['data'] as Json;
    Session.updateUser(data['user'] as Json);
    return data;
  }

  static Future<void> update({String? displayName, String? bio}) async {
    final res = await ApiClient.patch('/profile', body: {
      if (displayName != null) 'displayName': displayName,
      if (bio != null) 'bio': bio,
    });
    Session.updateUser((res['data'] as Json)['user'] as Json);
  }

  static Future<void> uploadAvatar(Uint8List bytes) async {
    final res = await ApiClient.upload('/profile/avatar', bytes);
    Session.updateUser((res['data'] as Json)['user'] as Json);
  }

  static Future<void> removeAvatar() async {
    final res = await ApiClient.delete('/profile/avatar');
    Session.updateUser((res['data'] as Json)['user'] as Json);
  }

  /// PATCH /api/profile/password — สำเร็จแล้วได้ token ใหม่
  static Future<void> changePassword(String current, String next, String confirm) async {
    final res = await ApiClient.patch('/profile/password', body: {
      'currentPassword': current,
      'newPassword': next,
      'confirmPassword': confirm,
    });
    final data = res['data'] as Json;
    ApiClient.token = data['token'] as String;
    Session.updateUser(data['user'] as Json);
  }
}

// ───────────────────────── การแจ้งเตือน (กระดิ่ง) ─────────────────────────
class NotificationApi {
  NotificationApi._();

  static Future<Paged<Json>> list({bool unreadOnly = false, int page = 1}) async {
    final res = await ApiClient.get('/notifications', query: {
      'unread': unreadOnly ? 'true' : null,
      'page': page,
      'limit': 50,
    });
    return _paged(res, (j) => j);
  }

  static Future<int> unreadCount() async {
    final res = await ApiClient.get('/notifications/unread-count');
    return ((res['data'] as Json)['count'] as num).toInt();
  }

  static Future<void> markRead(int id) => ApiClient.patch('/notifications/$id/read');

  static Future<void> markAllRead() => ApiClient.patch('/notifications/read-all');

  static Future<void> remove(int id) => ApiClient.delete('/notifications/$id');
}

// ───────────────────────── Admin ─────────────────────────
class AdminApi {
  AdminApi._();

  /// { totalRecipes, users: { all, user, admin }, reports: {...}, latestRecipes }
  static Future<Json> overview() async {
    final res = await ApiClient.get('/admin/overview');
    return res['data'] as Json;
  }

  static Future<List<Map<String, String>>> recipes({String? q}) => _all((page) async =>
      _paged(await ApiClient.get('/admin/recipes', query: {'q': q, 'page': page, 'limit': 50}),
          RecipeMapper.toMap));

  static Future<Map<String, String>> recipe(int id) async {
    final res = await ApiClient.get('/admin/recipes/$id');
    return RecipeMapper.toMap(res['data'] as Json);
  }

  /// ลบสูตรของผู้อื่น — ต้องมีเหตุผล (note) ระบบจะแจ้งเตือนเจ้าของสูตรให้
  static Future<void> deleteRecipe(int id, {required String note, String? reason}) =>
      ApiClient.delete('/admin/recipes/$id', body: {
        'note': note,
        if (reason != null) 'reason': reason,
      });

  /// { data: [users], counts: { all, user, admin } }
  static Future<Paged<Json>> users({String? q}) async =>
      _paged(await ApiClient.get('/admin/users', query: {'q': q, 'limit': 50}), (j) => j);

  static Future<Json> changeRole(int userId, String role) async {
    final res = await ApiClient.patch('/admin/users/$userId/role', body: {'role': role});
    return (res['data'] as Json)['user'] as Json;
  }

  /// { data: [reports], counts: { all, open, resolved, byCategory } }
  static Future<Paged<Json>> reports({String? status, String? category}) async =>
      _paged(
          await ApiClient.get('/admin/reports',
              query: {'status': status, 'category': category, 'limit': 50}),
          (j) => j);

  static Future<Json> updateReport(int id, {String? status, String? adminReply}) async {
    final res = await ApiClient.patch('/admin/reports/$id', body: {
      if (status != null) 'status': status,
      if (adminReply != null) 'adminReply': adminReply,
    });
    return res['data'] as Json;
  }

  static Future<void> deleteReport(int id) => ApiClient.delete('/admin/reports/$id');
}
