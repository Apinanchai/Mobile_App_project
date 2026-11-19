import 'package:flutter/material.dart';

import '../services/api.dart';
import 'admin_pages.dart';
import 'recipe_social_actions.dart';
import 'report_store.dart';
import 'user_avatar.dart';

const Color _primary = Color(0xFFC65A2B);
const Color _background = Color(0xFFFAF6F0);
const Color _textColor = Color(0xFF302B27);
const Color _secondary = Color(0xFF81776D);
const Color _border = Color(0xFFE5DDD3);
const Color _beige = Color(0xFFF0EAE1);
const Color _tint = Color(0xFFFBE9DD);
const Color _danger = Color(0xFFD9534F);

/// หน้า Admin: ดูความคิดเห็นที่ถูกรายงาน (เปิดจากรายละเอียดเรื่องที่แจ้ง)
///
/// แสดงบทสนทนารอบ ๆ ความคิดเห็นนั้น (คอมเมนต์ที่ตอบอยู่ + คำตอบใต้มัน)
/// ไฮไลต์คอมเมนต์ที่ถูกรายงาน และให้ Admin ลบพร้อมกรอกเหตุผลได้
/// คืนค่า true ถ้าลบความคิดเห็นแล้ว
class AdminReportedCommentScreen extends StatefulWidget {
  final ReportItem report;

  const AdminReportedCommentScreen({super.key, required this.report});

  @override
  State<AdminReportedCommentScreen> createState() =>
      _AdminReportedCommentScreenState();
}

class _AdminReportedCommentScreenState
    extends State<AdminReportedCommentScreen> {
  ReportItem get r => widget.report;

  bool _loading = true;
  bool _deleting = false;
  String? _error;

  CommentModel? _comment; // คอมเมนต์ที่ถูกรายงาน
  CommentModel? _parent; // คอมเมนต์ที่มันตอบกลับ (ถ้าเป็นการตอบกลับ)

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// หา comment ตาม id ในต้นไม้ความคิดเห็น พร้อมคอมเมนต์แม่
  (CommentModel, CommentModel?)? _find(
    List<CommentModel> list,
    String id, [
    CommentModel? parent,
  ]) {
    for (final c in list) {
      if (c.id == id) return (c, parent);
      final hit = _find(c.replies, id, c);
      if (hit != null) return hit;
    }
    return null;
  }

  /// GET /api/recipes/:id/comments แล้วหา comment ที่ถูกรายงาน
  Future<void> _load() async {
    final recipeId = r.commentRecipeId;
    if (recipeId == null || r.commentId == null) {
      setState(() {
        _loading = false;
        _error = 'ความคิดเห็นนี้ถูกลบไปแล้ว';
      });
      return;
    }
    try {
      final tree = [
        for (final j in await SocialApi.comments(recipeId)) CommentModel.fromJson(j),
      ];
      final hit = _find(tree, '${r.commentId}');
      if (!mounted) return;
      setState(() {
        _comment = hit?.$1;
        _parent = hit?.$2;
        _error = hit == null ? 'ความคิดเห็นนี้ถูกลบไปแล้ว' : null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'โหลดความคิดเห็นไม่สำเร็จ';
        _loading = false;
      });
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  /// ลบความคิดเห็น — ต้องกรอกเหตุผล (ส่งไปแจ้งเตือนเจ้าของคอมเมนต์)
  Future<void> _delete() async {
    final c = _comment;
    if (c == null) return;
    final controller = TextEditingController();
    String? error;
    final reason = await showDialog<String>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setDialog) => AlertDialog(
          backgroundColor: _background,
          title: const Text('ลบความคิดเห็น'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ลบความคิดเห็นของ "${c.authorName}" ใช่หรือไม่?'
                '${c.replies.isNotEmpty ? '\nคำตอบกลับ ${c.replies.length} รายการด้านล่างจะถูกลบด้วย' : ''}',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 3,
                maxLength: 255,
                onChanged: (_) {
                  if (error != null) setDialog(() => error = null);
                },
                decoration: InputDecoration(
                  hintText: 'เหตุผลที่ลบ เช่น ใช้คำไม่สุภาพ',
                  errorText: error,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const Text(
                'เจ้าของความคิดเห็นจะได้รับการแจ้งเตือนพร้อมเหตุผลนี้',
                style: TextStyle(fontSize: 11, color: _secondary),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: const Text('ยกเลิก', style: TextStyle(color: _secondary)),
            ),
            TextButton(
              onPressed: () {
                final text = controller.text.trim();
                if (text.isEmpty) {
                  setDialog(() => error = 'กรุณากรอกเหตุผลที่ลบ');
                  return;
                }
                Navigator.pop(d, text);
              },
              child: const Text(
                'ลบความคิดเห็น',
                style: TextStyle(color: _danger, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (reason == null || !mounted) return;

    setState(() => _deleting = true);
    try {
      await SocialApi.deleteComment(int.parse(c.id), reason: reason);
    } catch (e) {
      if (!mounted) return;
      setState(() => _deleting = false);
      _snack(e is ApiException ? e.message : 'ลบไม่สำเร็จ');
      return;
    }
    if (!mounted) return;
    _snack('ลบความคิดเห็นแล้ว และแจ้งเตือนเจ้าของความคิดเห็นแล้ว');
    Navigator.pop(context, true);
  }

  void _openRecipe() {
    final id = r.commentRecipeId;
    if (id == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdminRecipeReviewScreen(
          recipe: {'id': '$id', 'name': r.commentRecipeTitle ?? ''},
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        title: const Text(
          'ความคิดเห็นที่ถูกรายงาน',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _primary))
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                // อยู่ในสูตรไหน
                if (r.commentRecipeTitle != null)
                  InkWell(
                    onTap: _openRecipe,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _border),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.menu_book_outlined, color: _primary, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'ในสูตร "${r.commentRecipeTitle}"',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: _textColor,
                              ),
                            ),
                          ),
                          const Text('ดูสูตร', style: TextStyle(fontSize: 12, color: _primary)),
                          const Icon(Icons.chevron_right, color: _primary, size: 18),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                if (_error != null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _beige,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _error!,
                          style: const TextStyle(fontWeight: FontWeight.bold, color: _textColor),
                        ),
                        if (r.commentText != null || r.subject.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'ข้อความตอนที่ถูกรายงาน: ${r.commentText ?? r.subject}',
                            style: const TextStyle(fontSize: 12, color: _secondary),
                          ),
                        ],
                      ],
                    ),
                  )
                else ...[
                  if (_parent != null) ...[
                    const Text(
                      'ตอบกลับความคิดเห็นนี้',
                      style: TextStyle(fontSize: 12, color: _secondary),
                    ),
                    const SizedBox(height: 6),
                    _commentCard(_parent!, faded: true),
                    const SizedBox(height: 10),
                  ],
                  const Text(
                    'ความคิดเห็นที่ถูกรายงาน',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: _textColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _commentCard(_comment!, highlight: true),
                  if (_comment!.replies.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'คำตอบกลับ (${_comment!.replies.length})',
                      style: const TextStyle(fontSize: 12, color: _secondary),
                    ),
                    const SizedBox(height: 6),
                    for (final reply in _comment!.replies)
                      Padding(
                        padding: const EdgeInsets.only(left: 24, bottom: 8),
                        child: _commentCard(reply, faded: true),
                      ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _deleting ? null : _delete,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text(
                        'ลบความคิดเห็นนี้',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _danger,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _commentCard(CommentModel c, {bool highlight = false, bool faded = false}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highlight ? _tint : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlight ? _danger : _border,
          width: highlight ? 1.5 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(
            size: 34,
            fontSize: 13,
            url: c.authorAvatarUrl,
            letter: c.authorName.isNotEmpty ? c.authorName[0] : '?',
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.authorName,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: _textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(children: [
                    if (c.replyToAuthor != null)
                      TextSpan(
                        text: '@${c.replyToAuthor} ',
                        style: const TextStyle(color: _primary, fontWeight: FontWeight.bold),
                      ),
                    TextSpan(text: c.text),
                  ]),
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: faded ? _secondary : _textColor,
                  ),
                ),
                if (c.isEdited)
                  const Text('(แก้ไขแล้ว)', style: TextStyle(fontSize: 10, color: _secondary)),
              ],
            ),
          ),
          if (highlight) const Icon(Icons.flag, color: _danger, size: 18),
        ],
      ),
    );
  }
}
