import 'package:flutter/foundation.dart';

import '../services/api.dart';

/// ประเภทการแจ้งเตือน — ตรงกับ `type` ของ API `GET /api/notifications`
class NotificationType {
  static const recipeDeleted = 'recipe_deleted'; // admin ลบสูตรของเรา
  static const reportResolved = 'report_resolved'; // admin จัดการเรื่องที่เราแจ้งแล้ว
  static const recipeComment = 'recipe_comment'; // มีคนคอมเมนต์ในสูตรของเรา
  static const commentReply = 'comment_reply'; // มีคนตอบกลับคอมเมนต์ของเรา
  static const commentDeleted = 'comment_deleted'; // admin ลบคอมเมนต์ของเรา
}

/// 1 รายการแจ้งเตือน — ชื่อฟิลด์ตรงกับ JSON จาก backend
class NotificationItem {
  final int id;
  final String type;
  final String title;
  final String? message;
  final String? actorName;
  final int? recipeId;
  final int? commentId;
  final int? reportId;
  bool isRead;
  final DateTime createdAt;

  NotificationItem({
    required this.id,
    required this.type,
    required this.title,
    this.message,
    this.actorName,
    this.recipeId,
    this.commentId,
    this.reportId,
    this.isRead = false,
    required this.createdAt,
  });

  factory NotificationItem.fromJson(Map<String, dynamic> j) => NotificationItem(
        id: (j['id'] as num).toInt(),
        type: j['type'] as String,
        title: j['title'] as String,
        message: j['message'] as String?,
        actorName: (j['actor'] as Map?)?['displayName'] as String?,
        recipeId: (j['recipeId'] as num?)?.toInt(),
        commentId: (j['commentId'] as num?)?.toInt(),
        reportId: (j['reportId'] as num?)?.toInt(),
        isRead: j['isRead'] == true,
        createdAt: DateTime.tryParse('${j['createdAt']}')?.toLocal() ?? DateTime.now(),
      );
}

/// การแจ้งเตือนของผู้ใช้ที่ล็อกอินอยู่ (ข้อมูลจาก backend)
///
///   GET    /api/notifications              → รายการ + unreadCount
///   GET    /api/notifications/unread-count → ตัวเลขบนกระดิ่ง
///   PATCH  /api/notifications/:id/read     → อ่านแล้ว 1 รายการ
///   PATCH  /api/notifications/read-all     → อ่านทั้งหมด
///   DELETE /api/notifications/:id          → ลบ
class NotificationStore {
  NotificationStore._();

  /// ตัวเลขบนกระดิ่ง — ใช้กับ ValueListenableBuilder เพื่อให้ badge อัปเดตเอง
  static final ValueNotifier<int> unread = ValueNotifier<int>(0);

  static List<NotificationItem> items = [];

  static int get unreadCount => unread.value;

  static void _refresh() => unread.value = items.where((n) => !n.isRead).length;

  static void clear() {
    items = [];
    unread.value = 0;
  }

  /// เรียกตอนเปิดหน้า Home — อัปเดตเฉพาะตัวเลข
  static Future<void> refreshCount() async {
    unread.value = await NotificationApi.unreadCount();
  }

  /// เรียกตอนเปิดหน้าการแจ้งเตือน
  static Future<void> load() async {
    final page = await NotificationApi.list();
    items = [for (final j in page.items) NotificationItem.fromJson(j)];
    unread.value = (page.raw['unreadCount'] as num?)?.toInt() ??
        items.where((n) => !n.isRead).length;
  }

  static Future<void> markRead(NotificationItem n) async {
    if (n.isRead) return;
    n.isRead = true;
    _refresh();
    await NotificationApi.markRead(n.id);
  }

  static Future<void> markAllRead() async {
    for (final n in items) {
      n.isRead = true;
    }
    _refresh();
    await NotificationApi.markAllRead();
  }

  static Future<void> remove(NotificationItem n) async {
    items.remove(n);
    _refresh();
    await NotificationApi.remove(n.id);
  }
}
