import 'package:flutter/material.dart';

import '../services/api.dart';

/// หมวดของเรื่องที่แจ้ง (key ตรงกับ backend)
class ReportCategory {
  final String key;
  final String label;
  const ReportCategory(this.key, this.label);
}

/// การแจ้งปัญหา 1 เรื่อง — แปลงจาก JSON ของ /api/reports และ /api/admin/reports
class ReportItem {
  final String id;
  final String category; // key ของ ReportCategory
  final String subject; // ชื่อสูตร / ชื่อผู้ใช้ / หัวข้อ ที่เกี่ยวข้อง (ถ้ามี)
  final String detail;
  final String reporterName;
  final String reporterEmail;
  final String date;
  bool resolved;
  String adminReply; // ข้อความตอบกลับจาก Admin

  // รายการที่ถูกแจ้ง (null = ไม่ได้ผูก หรือถูกลบไปแล้ว)
  final int? recipeId;
  final String? recipeTitle;
  final int? commentId;
  final String? commentText;
  final String? reportedUserName;

  // ข้อมูลของความคิดเห็นที่ถูกรายงาน (ใช้เปิดดูจากหน้า Admin)
  final int? commentRecipeId;
  final String? commentRecipeTitle;
  final int? commentParentId;
  final int? commentAuthorId;
  final String? commentAuthorName;
  final String? commentAuthorAvatarUrl;

  ReportItem({
    required this.id,
    required this.category,
    required this.subject,
    required this.detail,
    required this.reporterName,
    required this.reporterEmail,
    required this.date,
    this.resolved = false,
    this.adminReply = '',
    this.recipeId,
    this.recipeTitle,
    this.commentId,
    this.commentText,
    this.reportedUserName,
    this.commentRecipeId,
    this.commentRecipeTitle,
    this.commentParentId,
    this.commentAuthorId,
    this.commentAuthorName,
    this.commentAuthorAvatarUrl,
  });

  factory ReportItem.fromJson(Map<String, dynamic> j) {
    final reporter = (j['reporter'] as Map?) ?? const {};
    final recipe = j['recipe'] as Map?;
    final comment = j['comment'] as Map?;
    final user = j['reportedUser'] as Map?;
    final commentAuthor = comment?['author'] as Map?;
    return ReportItem(
      id: '${j['id']}',
      category: '${j['category']}',
      subject: '${j['subject'] ?? ''}',
      detail: '${j['detail'] ?? ''}',
      reporterName: '${reporter['displayName'] ?? reporter['username'] ?? '-'}',
      reporterEmail: '${reporter['email'] ?? ''}',
      date: RecipeMapper.thaiDate(j['createdAt'] as String?),
      resolved: j['status'] == 'resolved',
      adminReply: '${j['adminReply'] ?? ''}',
      recipeId: (recipe?['id'] as num?)?.toInt(),
      recipeTitle: recipe?['title'] as String?,
      commentId: (comment?['id'] as num?)?.toInt(),
      commentText: comment?['text'] as String?,
      reportedUserName: user == null ? null : '${user['displayName']}',
      commentRecipeId: (comment?['recipeId'] as num?)?.toInt(),
      commentRecipeTitle: comment?['recipeTitle'] as String?,
      commentParentId: (comment?['parentId'] as num?)?.toInt(),
      commentAuthorId: (commentAuthor?['id'] as num?)?.toInt(),
      commentAuthorName: commentAuthor == null
          ? null
          : '${commentAuthor['displayName'] ?? commentAuthor['username']}',
      commentAuthorAvatarUrl: commentAuthor?['avatarUrl'] as String?,
    );
  }
}

class ReportStore {
  ReportStore._();

  static const List<ReportCategory> categories = [
    ReportCategory('recipe', 'สูตรอาหารไม่เหมาะสม'),
    ReportCategory('comment', 'ความคิดเห็นไม่เหมาะสม'),
    ReportCategory('user', 'ผู้ใช้งานมีพฤติกรรมไม่เหมาะสม'),
    ReportCategory('bug', 'แอปมีปัญหา / ใช้งานไม่ได้'),
    ReportCategory('other', 'อื่น ๆ'),
  ];

  static String labelOf(String key) => categories
      .firstWhere((c) => c.key == key, orElse: () => categories.last)
      .label;

  /// เรื่องทั้งหมด (หน้า Admin) — โหลดด้วย [loadAll]
  static List<ReportItem> reports = [];

  /// ยอดรวมจาก backend: { all, open, resolved, byCategory: {...} }
  static Map<String, dynamic> counts = const {};

  /// เรื่องที่ฉันแจ้ง — โหลดด้วย [loadMine]
  static List<ReportItem> mine = [];

  /// ผู้ใช้ส่งรายงาน (POST /api/reports)
  static Future<ReportItem> submit({
    required String category,
    String subject = '',
    required String detail,
    int? recipeId,
    int? commentId,
    int? reportedUserId,
  }) async {
    final s = subject.trim();
    final json = await ReportApi.create(
      category: category,
      // backend รับหัวข้อไม่เกิน 120 ตัว
      subject: s.length > 120 ? '${s.substring(0, 117)}...' : s,
      detail: detail.trim(),
      recipeId: recipeId,
      commentId: commentId,
      reportedUserId: reportedUserId,
    );
    final item = ReportItem.fromJson(json);
    mine.insert(0, item);
    return item;
  }

  static Future<void> loadMine() async {
    mine = [for (final j in await ReportApi.mine()) ReportItem.fromJson(j)];
  }

  /// GET /api/admin/reports (เรื่องที่รอดำเนินการขึ้นก่อน)
  static Future<void> loadAll({String? category}) async {
    final page = await AdminApi.reports(category: category);
    reports = [for (final j in page.items) ReportItem.fromJson(j)];
    counts = (page.raw['counts'] as Map<String, dynamic>?) ?? const {};
  }

  static int get openCount =>
      (counts['open'] as num?)?.toInt() ??
      reports.where((r) => !r.resolved).length;

  static int get totalCount =>
      (counts['all'] as num?)?.toInt() ?? reports.length;

  /// จำนวนเรื่องในแต่ละหมวด (แยกประเภท report)
  static int countOf(String category, {String status = 'all'}) {
    final by = counts['byCategory'] as Map?;
    final c = by?[category] as Map?;
    return (c?[status] as num?)?.toInt() ?? 0;
  }

  /// Admin ตอบกลับ / กด "จัดการแล้ว" (กดแล้วย้อนกลับไม่ได้)
  static Future<void> update(
    ReportItem r, {
    String? adminReply,
    bool resolve = false,
  }) async {
    final json = await AdminApi.updateReport(
      int.parse(r.id),
      adminReply: adminReply,
      status: resolve ? 'resolved' : null,
    );
    final fresh = ReportItem.fromJson(json);
    r.adminReply = fresh.adminReply;
    r.resolved = fresh.resolved;
  }

  static Future<void> delete(ReportItem r) async {
    await AdminApi.deleteReport(int.parse(r.id));
    reports.remove(r);
  }

  // เก็บจำนวนเรื่องค้างตอนแอดมินเปิดดูหน้าเรื่องที่แจ้งล่าสุด
  static final ValueNotifier<int> seenOpenCount = ValueNotifier<int>(0);

  // จำนวนเรื่องที่ยังไม่ถูกเปิดดูในหน้าเรื่องที่แจ้ง
  static int get unseenOpenCount {
    final diff = openCount - seenOpenCount.value;
    return diff > 0 ? diff : 0;
  }

  // เรียกเมื่อเข้าหน้าเรื่องที่แจ้ง เพื่อให้จุด/ตัวเลขหายไป
  static void markReportsAsSeen() {
    seenOpenCount.value = openCount;
  }
}
