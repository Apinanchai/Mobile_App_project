import '../services/api.dart';
import 'favorite_store.dart';
import 'report_store.dart';

/// ผู้ใช้ 1 คนในหน้า Admin (จาก GET /api/admin/users)
class AdminUser {
  final int id;
  final String name;
  final String email;
  final String? avatarUrl;
  String role; // 'ADMIN' หรือ 'USER' (backend ใช้ตัวเล็ก admin/user)
  final int recipeCount;
  final bool isCurrentUser;

  AdminUser({
    required this.id,
    required this.name,
    required this.email,
    this.avatarUrl,
    required this.role,
    this.recipeCount = 0,
    this.isCurrentUser = false,
  });

  factory AdminUser.fromJson(Map<String, dynamic> j) => AdminUser(
        id: (j['id'] as num).toInt(),
        name: '${j['displayName'] ?? j['username'] ?? ''}',
        email: '${j['email'] ?? ''}',
        avatarUrl: j['avatarUrl'] as String?,
        role: '${j['role'] ?? 'user'}'.toUpperCase(),
        recipeCount: (j['recipeCount'] as num?)?.toInt() ?? 0,
        isCurrentUser: j['isCurrentUser'] == true,
      );

  bool get isAdmin => role == 'ADMIN';
}

/// ข้อมูลของหน้า Admin — ดึงจาก /api/admin/*
class AdminStore {
  AdminStore._();

  static List<AdminUser> users = [];

  /// สูตรทั้งหมด (หน้า "จัดการสูตรอาหาร") ล่าสุดอยู่บนสุด
  static List<Map<String, String>> allRecipes = [];

  /// สูตรล่าสุด 5 รายการ (หน้าแรกของ Admin)
  static List<Map<String, String>> latestRecipes = [];

  static int _recipeCount = 0;
  static Map<String, dynamic> _userCounts = const {};

  /// GET /api/admin/overview — ตัวเลขบนหน้าแรกของ Admin
  static Future<void> loadOverview() async {
    final data = await AdminApi.overview();
    _recipeCount = (data['totalRecipes'] as num?)?.toInt() ?? 0;
    _userCounts = (data['users'] as Map<String, dynamic>?) ?? const {};
    ReportStore.counts = (data['reports'] as Map<String, dynamic>?) ?? const {};
    latestRecipes = RecipeMapper.toMaps(data['latestRecipes']);
  }

  /// GET /api/admin/recipes
  static Future<void> loadRecipes({String? q}) async {
    allRecipes = await AdminApi.recipes(q: q);
  }

  /// GET /api/admin/users
  static Future<void> loadUsers() async {
    final page = await AdminApi.users();
    users = [for (final j in page.items) AdminUser.fromJson(j)];
    _userCounts = (page.raw['counts'] as Map<String, dynamic>?) ?? _userCounts;
  }

  /// ลบสูตร (Admin) — ต้องมีเหตุผล ระบบจะส่งการแจ้งเตือนถึงเจ้าของสูตร
  static Future<void> deleteRecipe(Map<String, String> r, {required String reason}) async {
    final id = RecipeMapper.idOf(r);
    if (id == null) return;
    await AdminApi.deleteRecipe(id, note: reason);
    allRecipes.removeWhere((x) => x['id'] == r['id']);
    latestRecipes.removeWhere((x) => x['id'] == r['id']);
    FavoriteStore.forget(r);
    _recipeCount = (_recipeCount - 1).clamp(0, 1 << 30);
  }

  /// PATCH /api/admin/users/:id/role
  static Future<void> changeRole(AdminUser u, String role) async {
    final json = await AdminApi.changeRole(u.id, role.toLowerCase());
    u.role = '${json['role']}'.toUpperCase();
    final admins = users.where((x) => x.isAdmin).length;
    _userCounts = {'all': users.length, 'admin': admins, 'user': users.length - admins};
  }

  static int get recipeCount => _recipeCount;
  static int get userCount => (_userCounts['all'] as num?)?.toInt() ?? users.length;
  static int get adminCount =>
      (_userCounts['admin'] as num?)?.toInt() ?? users.where((u) => u.isAdmin).length;
  static int get memberCount => userCount - adminCount;

  /// ชื่อเจ้าของสูตร
  static String ownerName(Map<String, String> r) => r['author'] ?? '-';

  /// role ของเจ้าของสูตร ('ADMIN' / 'USER')
  static String ownerRole(Map<String, String> r) =>
      (r['authorRole'] ?? 'USER').toUpperCase();
}
