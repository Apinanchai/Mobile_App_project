import 'package:flutter/material.dart';
import 'notification_store.dart';
import '../services/api.dart';

/// หน้า "การแจ้งเตือน" — เปิดจากไอคอนกระดิ่งข้างรูปโปรไฟล์ในหน้า Home
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await NotificationStore.load();
    } catch (e) {
      _error = e is ApiException ? e.message : 'โหลดการแจ้งเตือนไม่สำเร็จ';
    }
    if (mounted) setState(() => _loading = false);
  }

  /// เรียก API แบบไม่ต้องรอ ถ้าพลาดแจ้งเป็น SnackBar
  void _send(Future<void> Function() action) {
    action().catchError((Object e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e is ApiException ? e.message : 'ทำรายการไม่สำเร็จ')),
      );
    });
  }

  static const Color primary = Color(0xFFC65A2B);
  static const Color background = Color(0xFFFAF6F0);
  static const Color textColor = Color(0xFF302B27);
  static const Color secondary = Color(0xFF81776D);
  static const Color border = Color(0xFFE5DDD3);
  static const Color beige = Color(0xFFF0EAE1);
  static const Color unreadBg = Color(0xFFFDF0E8);

  IconData _iconOf(String type) {
    switch (type) {
      case NotificationType.recipeDeleted:
        return Icons.delete_outline;
      case NotificationType.reportResolved:
        return Icons.task_alt;
      case NotificationType.recipeComment:
        return Icons.chat_bubble_outline;
      case NotificationType.commentReply:
        return Icons.reply;
      case NotificationType.commentDeleted:
        return Icons.comments_disabled_outlined;
      default:
        return Icons.notifications_none;
    }
  }

  Color _colorOf(String type) {
    switch (type) {
      case NotificationType.recipeDeleted:
      case NotificationType.commentDeleted:
        return const Color(0xFFC0392B);
      case NotificationType.reportResolved:
        return const Color(0xFF2E7D32);
      default:
        return primary;
    }
  }

  String _timeAgo(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'เมื่อสักครู่';
    if (d.inMinutes < 60) return '${d.inMinutes} นาทีที่แล้ว';
    if (d.inHours < 24) return '${d.inHours} ชั่วโมงที่แล้ว';
    if (d.inDays < 7) return '${d.inDays} วันที่แล้ว';
    return '${t.day}/${t.month}/${t.year + 543}';
  }

  void _open(NotificationItem n) {
    _send(() => NotificationStore.markRead(n)); // PATCH /api/notifications/{id}/read
    setState(() {});
    showModalBottomSheet(
      context: context,
      backgroundColor: background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_iconOf(n.type), color: _colorOf(n.type)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    n.title,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textColor),
                  ),
                ),
              ],
            ),
            if (n.message != null && n.message!.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: beige,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(n.message!, style: const TextStyle(fontSize: 16, color: textColor, height: 1.4)),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              '${n.actorName != null ? '${n.actorName} · ' : ''}${_timeAgo(n.createdAt)}',
              style: const TextStyle(fontSize: 14, color: secondary),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = NotificationStore.items;
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        elevation: 0,
        foregroundColor: textColor,
        title: const Text('การแจ้งเตือน', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          if (NotificationStore.unreadCount > 0)
            TextButton(
              onPressed: () {
                _send(NotificationStore.markAllRead); // PATCH /api/notifications/read-all
                setState(() {});
              },
              child: const Text('อ่านทั้งหมด', style: TextStyle(color: primary)),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: primary))
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, style: const TextStyle(color: secondary)),
                  TextButton(onPressed: _load, child: const Text('ลองใหม่')),
                ],
              ),
            )
          : items.isEmpty
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.notifications_off_outlined, size: 56, color: secondary),
                  SizedBox(height: 12),
                  Text('ยังไม่มีการแจ้งเตือน', style: TextStyle(fontSize: 17, color: secondary)),
                ],
              ),
            )
          : RefreshIndicator(
              color: primary,
              onRefresh: _load,
              child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final n = items[i];
                return Dismissible(
                  key: ValueKey(n.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    decoration: BoxDecoration(
                      color: const Color(0xFFC0392B),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.delete_outline, color: Colors.white),
                  ),
                  onDismissed: (_) {
                    _send(() => NotificationStore.remove(n)); // DELETE /api/notifications/{id}
                    setState(() {});
                  },
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _open(n),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: n.isRead ? Colors.white : unreadBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: beige,
                            child: Icon(_iconOf(n.type), color: _colorOf(n.type), size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  n.title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: textColor,
                                    fontWeight: n.isRead ? FontWeight.w500 : FontWeight.bold,
                                  ),
                                ),
                                if (n.message != null && n.message!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    n.message!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 14, color: secondary),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Text(_timeAgo(n.createdAt), style: const TextStyle(fontSize: 12, color: secondary)),
                              ],
                            ),
                          ),
                          if (!n.isRead)
                            Container(
                              margin: const EdgeInsets.only(left: 8, top: 6),
                              width: 9,
                              height: 9,
                              decoration: const BoxDecoration(color: primary, shape: BoxShape.circle),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            ),
    );
  }
}
