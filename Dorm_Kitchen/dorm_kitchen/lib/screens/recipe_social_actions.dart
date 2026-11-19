import 'package:flutter/material.dart';
import 'user_profile_store.dart';
import 'user_avatar.dart';
import 'report_problem_screen.dart';
import '../services/api.dart';

/// ความคิดเห็น 1 รายการ (ตรงกับ JSON จาก GET /api/recipes/:id/comments)
class CommentModel {
  final String id;
  final int? authorId;
  final String authorName;
  final String? authorAvatarUrl;
  String text;
  final String? replyToAuthor;
  int likes;
  bool isLikedByMe;
  final bool isMine;
  bool isEdited;
  final List<CommentModel> replies;
  bool isRepliesExpanded;

  CommentModel({
    required this.id,
    this.authorId,
    required this.authorName,
    this.authorAvatarUrl,
    required this.text,
    this.replyToAuthor,
    this.likes = 0,
    this.isLikedByMe = false,
    this.isMine = false,
    this.isEdited = false,
    List<CommentModel>? replies,
    this.isRepliesExpanded = false,
  }) : replies = replies ?? [];

  factory CommentModel.fromJson(
    Map<String, dynamic> j, {
    Set<String> expanded = const {},
  }) {
    final author = (j['author'] as Map?) ?? const {};
    final replyTo = j['replyTo'] as Map?;
    final id = '${j['id']}';
    return CommentModel(
      id: id,
      authorId: (author['id'] as num?)?.toInt(),
      authorName: '${author['displayName'] ?? author['username'] ?? ''}',
      authorAvatarUrl: author['avatarUrl'] as String?,
      text: '${j['text'] ?? ''}',
      replyToAuthor: replyTo == null ? null : '${replyTo['displayName']}',
      likes: (j['likeCount'] as num?)?.toInt() ?? 0,
      isLikedByMe: j['isLiked'] == true,
      isMine: j['isMine'] == true,
      isEdited: j['isEdited'] == true,
      isRepliesExpanded: expanded.contains(id),
      replies: [
        for (final r in (j['replies'] as List? ?? const []))
          CommentModel.fromJson(r as Map<String, dynamic>, expanded: expanded),
      ],
    );
  }
}

// ถูกใจ + ความคิดเห็นของแต่ละสูตร (เก็บที่ backend)
// คีย์ของแต่ละสูตรคือ id ของสูตร (เป็นข้อความ) ไม่ใช่ชื่อสูตรแล้ว
// เพราะชื่อสูตรซ้ำกันได้
class RecipeSocialStore extends ChangeNotifier {
  static final RecipeSocialStore instance = RecipeSocialStore._();

  RecipeSocialStore._();

  final Map<String, int> _likes = {};
  final Set<String> _likedByMe = {};
  final Map<String, int> _commentCounts = {};
  final Map<String, List<CommentModel>> _comments = {};
  final Set<String> _loading = {};
  final Set<String> _expanded = {};

  /// รับค่าเริ่มต้นจากข้อมูลสูตร (likeCount / isLiked / commentCount)
  void seed(Map? recipe) {
    final key = '${recipe?['id'] ?? ''}';
    if (key.isEmpty) return;
    final likes = int.tryParse('${recipe?['likeCount']}');
    if (likes != null) _likes[key] = likes;
    if (recipe?['isLiked'] != null) {
      if ('${recipe?['isLiked']}' == 'true') {
        _likedByMe.add(key);
      } else {
        _likedByMe.remove(key);
      }
    }
    final comments = int.tryParse('${recipe?['commentCount']}');
    if (comments != null) _commentCounts[key] = comments;
  }

  void clear() {
    _likes.clear();
    _likedByMe.clear();
    _commentCounts.clear();
    _comments.clear();
  }

  int likeCount(String key) => _likes[key] ?? 0;

  bool isLiked(String key) => _likedByMe.contains(key);

  bool isLoading(String key) => _loading.contains(key);

  List<CommentModel> comments(String key) =>
      List.unmodifiable(_comments[key] ?? []);

  int commentCount(String key) {
    final list = _comments[key];
    if (list == null) return _commentCounts[key] ?? 0;
    int count(List<CommentModel> l) =>
        l.fold(l.length, (n, c) => n + count(c.replies));
    return count(list);
  }

  int? _id(String key) => int.tryParse(key);

  /// GET /api/recipes/:id/comments
  Future<void> loadComments(String key) async {
    final id = _id(key);
    if (id == null) return;
    _loading.add(key);
    notifyListeners();
    try {
      final list = await SocialApi.comments(id);
      _comments[key] = [
        for (final j in list) CommentModel.fromJson(j, expanded: _expanded),
      ];
      _commentCounts[key] = commentCount(key);
    } finally {
      _loading.remove(key);
      notifyListeners();
    }
  }

  /// PUT / DELETE /api/recipes/:id/like
  Future<void> toggleLike(String key) async {
    if (UserProfileStore.isAdmin) return;
    final id = _id(key);
    if (id == null) return;
    final liked = isLiked(key);
    final before = likeCount(key);
    // อัปเดตหน้าจอก่อน แล้วค่อยใช้ตัวเลขจริงจาก server
    if (liked) {
      _likedByMe.remove(key);
      _likes[key] = (before - 1).clamp(0, 999999);
    } else {
      _likedByMe.add(key);
      _likes[key] = before + 1;
    }
    notifyListeners();
    try {
      final res = await SocialApi.setRecipeLike(id, !liked);
      _likes[key] = (res['likeCount'] as num).toInt();
    } catch (e) {
      if (liked) {
        _likedByMe.add(key);
      } else {
        _likedByMe.remove(key);
      }
      _likes[key] = before;
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<void> addComment(String key, String text) async {
    if (UserProfileStore.isAdmin) return;
    final id = _id(key);
    if (id == null || text.trim().isEmpty) return;
    await SocialApi.addComment(id, text.trim());
    await loadComments(key);
  }

  Future<void> addReply(
    String key,
    String targetCommentId,
    String replyToName,
    String text,
  ) async {
    if (UserProfileStore.isAdmin) return;
    final id = _id(key);
    if (id == null || text.trim().isEmpty) return;
    await SocialApi.addComment(
      id,
      text.trim(),
      parentId: int.tryParse(targetCommentId),
    );
    _expanded.add(targetCommentId); // เปิดดูคำตอบที่เพิ่งเขียน
    await loadComments(key);
  }

  Future<void> editComment(String key, String commentId, String newText) async {
    if (UserProfileStore.isAdmin) return;
    final cid = int.tryParse(commentId);
    if (cid == null || newText.trim().isEmpty) return;
    await SocialApi.editComment(cid, newText.trim());
    await loadComments(key);
  }

  /// ลบความคิดเห็น (คำตอบด้านในจะหายไปด้วย)
  Future<void> deleteComment(
    String key,
    String commentId, {
    String? reason,
  }) async {
    final cid = int.tryParse(commentId);
    if (cid == null) return;
    await SocialApi.deleteComment(cid, reason: reason);
    await loadComments(key);
  }

  CommentModel? _find(List<CommentModel> list, String id) {
    for (final c in list) {
      if (c.id == id) return c;
      final r = _find(c.replies, id);
      if (r != null) return r;
    }
    return null;
  }

  Future<void> toggleCommentLike(String key, String commentId) async {
    if (UserProfileStore.isAdmin) return;
    final c = _find(_comments[key] ?? const [], commentId);
    final cid = int.tryParse(commentId);
    if (c == null || cid == null) return;
    final liked = c.isLikedByMe;
    c.isLikedByMe = !liked;
    c.likes = (c.likes + (liked ? -1 : 1)).clamp(0, 999999);
    notifyListeners();
    try {
      final res = await SocialApi.setCommentLike(cid, !liked);
      c.likes = (res['likeCount'] as num?)?.toInt() ?? c.likes;
    } catch (e) {
      c.isLikedByMe = liked;
      c.likes = (c.likes + (liked ? 1 : -1)).clamp(0, 999999);
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  void setExpanded(String commentId, bool open) {
    if (open) {
      _expanded.add(commentId);
    } else {
      _expanded.remove(commentId);
    }
  }
}

class RecipeSocialActions extends StatefulWidget {
  final String recipeName;

  /// ข้อมูลสูตร (ต้องมี id) — ใช้ดึง/ส่งถูกใจและความคิดเห็นไปที่ backend
  final Map? recipe;

  const RecipeSocialActions({super.key, required this.recipeName, this.recipe});

  @override
  State<RecipeSocialActions> createState() => _RecipeSocialActionsState();
}

class _RecipeSocialActionsState extends State<RecipeSocialActions> {
  static const Color primary = Color(0xFFC65A2B);
  static const Color secondary = Color(0xFF81776D);
  static const Color border = Color(0xFFE5DDD3);
  static const Color beige = Color(0xFFF0EAE1);
  static const Color commentBg = Color(0xFFFAF6F0);

  String? replyingToCommentId;
  String? replyingToAuthorName;
  String? editingCommentId;
  bool _sending = false;

  RecipeSocialStore get _store => RecipeSocialStore.instance;

  /// คีย์ของสูตรใน store = id ของสูตร
  String get _key => '${widget.recipe?['id'] ?? widget.recipeName}';

  @override
  void initState() {
    super.initState();
    _store.seed(widget.recipe);
  }

  @override
  void didUpdateWidget(covariant RecipeSocialActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recipe != widget.recipe) _store.seed(widget.recipe);
  }

  void _showError(BuildContext context, Object e) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            e is ApiException ? e.firstDetail : 'เกิดข้อผิดพลาด กรุณาลองใหม่',
          ),
        ),
      );
  }

  bool get _isAdmin => UserProfileStore.isAdmin;

  Future<void> _showAdminDeleteWithReasonDialog(
    BuildContext sheetContext,
    CommentModel comment,
  ) async {
    final reasonController = TextEditingController();
    String? error;

    final reason = await showDialog<String>(
      context: sheetContext,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          backgroundColor: commentBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: border, width: 1),
          ),
          title: const Text(
            'ลบความคิดเห็น',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF302B27),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ต้องการลบความคิดเห็นของ "${comment.authorName}" ออกจากระบบใช่หรือไม่?\nลบแล้วกู้คืนไม่ได้',
                style: const TextStyle(fontSize: 13, color: Color(0xFF302B27)),
              ),
              const SizedBox(height: 14),
              const Text(
                'เหตุผลที่ลบ *',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Color(0xFF302B27),
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: reasonController,
                maxLines: 3,
                maxLength: 255,
                autofocus: true,
                onChanged: (_) {
                  if (error != null) setDialog(() => error = null);
                },
                decoration: InputDecoration(
                  hintText: 'เช่น เนื้อหาไม่เหมาะสม / สแปม / คำหยาบคาย',
                  hintStyle: const TextStyle(fontSize: 13, color: secondary),
                  errorText: error,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const Text(
                'ผู้เขียนความคิดเห็นจะได้รับการแจ้งเตือนพร้อมเหตุผลนี้',
                style: TextStyle(fontSize: 11, color: secondary),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'ยกเลิก',
                style: TextStyle(color: secondary, fontWeight: FontWeight.bold),
              ),
            ),
            TextButton(
              onPressed: () {
                final text = reasonController.text.trim();
                if (text.isEmpty) {
                  setDialog(() => error = 'กรุณากรอกเหตุผลที่ลบ');
                  return;
                }
                Navigator.pop(dialogContext, text);
              },
              child: const Text(
                'ลบความคิดเห็น',
                style: TextStyle(color: primary, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );

    reasonController.dispose();

    if (reason == null || !sheetContext.mounted) return;
    await _run(
      sheetContext,
      () => _store.deleteComment(_key, comment.id, reason: reason),
    );
  }

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (e) {
      if (context.mounted) _showError(context, e);
    }
  }

  void _showComments(BuildContext context) {
    final controller = TextEditingController();
    _run(context, () => _store.loadComments(_key));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setStateSheet) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 20,
                  bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
                ),
                child: SizedBox(
                  height: MediaQuery.of(sheetContext).size.height * 0.65,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'ความคิดเห็น · ${widget.recipeName}',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF302B27),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      Expanded(
                        child: AnimatedBuilder(
                          animation: RecipeSocialStore.instance,
                          builder: (context, child) {
                            final comments = _store.comments(_key);

                            if (comments.isEmpty && _store.isLoading(_key)) {
                              return const Center(
                                child: CircularProgressIndicator(
                                  color: primary,
                                ),
                              );
                            }

                            if (comments.isEmpty) {
                              return const Center(
                                child: Text(
                                  'ยังไม่มีความคิดเห็น',
                                  style: TextStyle(color: secondary),
                                ),
                              );
                            }

                            return ListView.builder(
                              itemCount: comments.length,
                              itemBuilder: (context, index) {
                                final comment = comments[index];
                                return _buildCommentItem(
                                  sheetContext, // ส่ง sheetContext ไปใช้เปิด Dialog ยืนยันการลบ
                                  comment,
                                  setStateSheet: setStateSheet,
                                  controller: controller,
                                );
                              },
                            );
                          },
                        ),
                      ),

                      if (!_isAdmin) ...[
                        if (replyingToAuthorName != null ||
                            editingCommentId != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: beige,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Text(
                                  editingCommentId != null
                                      ? 'กำลังแก้ไขความคิดเห็น'
                                      : 'กำลังตอบกลับ @$replyingToAuthorName',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Spacer(),
                                GestureDetector(
                                  onTap: () {
                                    setStateSheet(() {
                                      replyingToCommentId = null;
                                      replyingToAuthorName = null;
                                      editingCommentId = null;
                                      controller.clear();
                                    });
                                  },
                                  child: const Icon(
                                    Icons.close,
                                    size: 16,
                                    color: secondary,
                                  ),
                                ),
                              ],
                            ),
                          ),

                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: controller,
                                decoration: InputDecoration(
                                  hintText: editingCommentId != null
                                      ? 'แก้ไขความคิดเห็นของคุณ...'
                                      : (replyingToAuthorName != null
                                            ? 'ตอบกลับ @$replyingToAuthorName...'
                                            : 'เขียนความคิดเห็น...'),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: border),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              onPressed: _sending
                                  ? null
                                  : () async {
                                      final text = controller.text;
                                      if (text.trim().isEmpty) return;
                                      setStateSheet(() => _sending = true);
                                      try {
                                        if (editingCommentId != null) {
                                          await _store.editComment(
                                            _key,
                                            editingCommentId!,
                                            text,
                                          );
                                        } else if (replyingToCommentId !=
                                            null) {
                                          await _store.addReply(
                                            _key,
                                            replyingToCommentId!,
                                            replyingToAuthorName!,
                                            text,
                                          );
                                        } else {
                                          await _store.addComment(_key, text);
                                        }
                                        editingCommentId = null;
                                        replyingToCommentId = null;
                                        replyingToAuthorName = null;
                                        controller.clear();
                                      } catch (e) {
                                        if (sheetContext.mounted) {
                                          _showError(sheetContext, e);
                                        }
                                      } finally {
                                        if (sheetContext.mounted) {
                                          setStateSheet(() => _sending = false);
                                        } else {
                                          _sending = false;
                                        }
                                      }
                                    },
                              icon: const Icon(Icons.send, color: primary),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(controller.dispose);
  }

  // ฟังก์ชันแสดง Pop-up ยืนยันการลบคอมเมนต์
  void _showDeleteConfirmDialog(BuildContext sheetContext, String commentId) {
    showDialog(
      context: sheetContext,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: commentBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: border, width: 1),
          ),
          title: const Text(
            'ลบความคิดเห็น',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF302B27),
            ),
          ),
          content: const Text(
            'คุณต้องการลบความคิดเห็นนี้ใช่หรือไม่?',
            style: TextStyle(fontSize: 14, color: secondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'ยกเลิก',
                style: TextStyle(color: secondary, fontWeight: FontWeight.bold),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext); // ปิด Dialog
                _run(sheetContext, () => _store.deleteComment(_key, commentId));
              },
              child: const Text(
                'ลบ',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// แจ้ง Admin ว่าความคิดเห็นนี้ไม่เหมาะสม (ส่งจริงผ่าน POST /api/reports)
  void _reportComment(BuildContext sheetContext, CommentModel comment) {
    Navigator.push(
      sheetContext,
      MaterialPageRoute(
        builder: (_) => ReportProblemScreen(
          initialCategory: 'comment',
          subject: '${comment.authorName}: "${comment.text}"',
          commentId: int.tryParse(comment.id),
          reportedUserId: comment.authorId,
        ),
      ),
    );
  }

  Widget _buildCommentItem(
    BuildContext sheetContext,
    CommentModel comment, {
    required StateSetter setStateSheet,
    required TextEditingController controller,
  }) {
    final isMyComment = comment.isMine;
    // Admin ลบความคิดเห็นของคนอื่นได้ (เช่น ที่ถูกรายงาน)
    final canDelete = isMyComment || UserProfileStore.isAdmin;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: commentBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                UserAvatar(
                  size: 36,
                  fontSize: 14,
                  backgroundColor: const Color(0xFFE5DDD3),
                  url: comment.authorAvatarUrl,
                  letter: comment.authorName.isNotEmpty
                      ? comment.authorName[0]
                      : 'พ',
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            comment.authorName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Color(0xFF302B27),
                            ),
                          ),
                          const Spacer(),
                          if (isMyComment) // คอมเมนต์ของตัวเองยังใช้จุดสามจุดเพื่อแก้ไข/ลบได้เหมือนเดิม
                            PopupMenuButton<String>(
                              icon: const Icon(
                                Icons.more_vert,
                                size: 16,
                                color: secondary,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              color: commentBg,
                              elevation: 4,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(
                                  color: border,
                                  width: 0.8,
                                ),
                              ),
                              onSelected: (value) {
                                if (value == 'edit') {
                                  setStateSheet(() {
                                    editingCommentId = comment.id;
                                    replyingToCommentId = null;
                                    replyingToAuthorName = null;
                                    controller.text = comment.text;
                                  });
                                } else if (value == 'delete') {
                                  _showDeleteConfirmDialog(
                                    sheetContext,
                                    comment.id,
                                  );
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text(
                                    'แก้ไขข้อความ',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF302B27),
                                    ),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(
                                    'ลบความคิดเห็น',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.red,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else // คอมเมนต์ของคนอื่นเปลี่ยนเป็นไอคอนรูปรีพอต กดทีเดียวเปิดหน้ารายงานทันที
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (canDelete)
                                  InkWell(
                                    onTap: () => _isAdmin
                                        ? _showAdminDeleteWithReasonDialog(
                                            sheetContext,
                                            comment,
                                          )
                                        : _showDeleteConfirmDialog(
                                            sheetContext,
                                            comment.id,
                                          ),
                                    borderRadius: BorderRadius.circular(12),
                                    child: const Padding(
                                      padding: EdgeInsets.only(right: 6),
                                      child: Icon(
                                        Icons.delete_outline,
                                        size: 16,
                                        color: Colors.red,
                                      ),
                                    ),
                                  ),
                                InkWell(
                                  onTap: () {
                                    Navigator.push(
                                      sheetContext,
                                      MaterialPageRoute(
                                        builder: (_) => ReportProblemScreen(
                                          initialCategory: 'comment',
                                          subject:
                                              '${comment.authorName}: "${comment.text}"',
                                          commentId: int.tryParse(comment.id),
                                        ),
                                      ),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(12),
                                  child: const Icon(
                                    Icons.flag_outlined,
                                    size: 16,
                                    color: secondary,
                                  ),
                                ),
                              ],
                            ),
                            // Admin ลบคอมเมนต์ของคนอื่นได้
                            if (canDelete)
                              InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => _showDeleteConfirmDialog(sheetContext, comment.id),
                                child: const Tooltip(
                                  message: 'ลบความคิดเห็น (Admin)',
                                  child: Padding(
                                    padding: EdgeInsets.all(4),
                                    child: Icon(Icons.delete_outline, size: 18, color: secondary),
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      RichText(
                        text: TextSpan(
                          style: const TextStyle(
                            color: Color(0xFF302B27),
                            fontSize: 13,
                          ),
                          children: [
                            if (comment.replyToAuthor != null)
                              TextSpan(
                                text: '@${comment.replyToAuthor} ',
                                style: const TextStyle(
                                  color: primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            TextSpan(text: comment.text),
                          ],
                        ),
                      ),
                      if (!_isAdmin) ...[
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () {
                            setStateSheet(() {
                              replyingToCommentId = comment.id;
                              replyingToAuthorName = comment.authorName;
                              editingCommentId = null;
                            });
                          },
                          child: const Text(
                            'ตอบกลับ',
                            style: TextStyle(
                              fontSize: 12,
                              color: secondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_isAdmin) // ถ้าเป็น Admin ให้แสดงแค่ไอคอนหัวใจ กดไลค์ไม่ได้
                      const Icon(
                        Icons.favorite_border,
                        size: 20,
                        color: secondary,
                      )
                    else // ถ้าไม่ใช่ Admin ให้ใช้ปุ่มกดไลค์เดิม
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => _run(
                          sheetContext,
                          () => _store.toggleCommentLike(_key, comment.id),
                        ),
                        icon: Icon(
                          comment.isLikedByMe
                              ? Icons.favorite
                              : Icons.favorite_border,
                          size: 20,
                          color: comment.isLikedByMe ? Colors.red : secondary,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      '${comment.likes}',
                      style: const TextStyle(fontSize: 11, color: secondary),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (comment.replies.isNotEmpty) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 48),
              child: GestureDetector(
                onTap: () {
                  setStateSheet(() {
                    comment.isRepliesExpanded = !comment.isRepliesExpanded;
                    _store.setExpanded(comment.id, comment.isRepliesExpanded);
                  });
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 24,
                      height: 1,
                      color: secondary.withOpacity(0.4),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      comment.isRepliesExpanded
                          ? 'ซ่อนการตอบกลับ'
                          : 'ดูการตอบกลับ (${comment.replies.length} รายการ)',
                      style: const TextStyle(
                        fontSize: 12,
                        color: secondary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          if (comment.replies.isNotEmpty && comment.isRepliesExpanded) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 28),
              child: Column(
                children: comment.replies
                    .map(
                      (reply) => _buildCommentItem(
                        sheetContext,
                        reply,
                        setStateSheet: setStateSheet,
                        controller: controller,
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: RecipeSocialStore.instance,
      builder: (context, child) {
        final store = _store;
        final liked = store.isLiked(_key);
        final likes = store.likeCount(_key);
        final commentsCount = store.commentCount(_key);

        return Row(
          children: [
            if (_isAdmin)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.favorite_border,
                      color: secondary,
                      size: 21,
                    ),
                    const SizedBox(width: 5),
                    Text('$likes', style: const TextStyle(color: secondary)),
                  ],
                ),
              )
            else
              InkWell(
                onTap: () => _run(context, () => store.toggleLike(_key)),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        liked ? Icons.favorite : Icons.favorite_border,
                        color: liked ? Colors.red : secondary,
                        size: 21,
                      ),
                      const SizedBox(width: 5),
                      Text('$likes', style: const TextStyle(color: secondary)),
                    ],
                  ),
                ),
              ),
            const SizedBox(width: 12),
            InkWell(
              onTap: () => _showComments(context),
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.chat_bubble_outline,
                      color: secondary,
                      size: 20,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '$commentsCount',
                      style: const TextStyle(color: secondary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}