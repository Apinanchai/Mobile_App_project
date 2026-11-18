import 'package:flutter/material.dart';
import 'user_profile_store.dart'; // ดึงชื่อและโปรไฟล์ผู้ใช้ปัจจุบัน

class CommentModel {
  final String id;
  final String authorName;
  final String text;
  int likes;
  bool isLikedByMe;
  final List<CommentModel> replies;

  CommentModel({
    required this.id,
    required this.authorName,
    required this.text,
    this.likes = 0,
    this.isLikedByMe = false,
    List<CommentModel>? replies,
  }) : replies = replies ?? [];
}

class RecipeSocialStore extends ChangeNotifier {
  static final RecipeSocialStore instance = RecipeSocialStore._();

  RecipeSocialStore._();

  final Map<String, int> _likes = {};
  final Set<String> _likedByMe = {};
  
  // เปลี่ยนเก็บเป็น List ของ CommentModel
  final Map<String, List<CommentModel>> _comments = {};

  int likeCount(String recipeName) => _likes[recipeName] ?? 0;

  bool isLiked(String recipeName) => _likedByMe.contains(recipeName);

  List<CommentModel> comments(String recipeName) =>
      List.unmodifiable(_comments[recipeName] ?? []);

  void toggleLike(String recipeName) {
    if (_likedByMe.contains(recipeName)) {
      _likedByMe.remove(recipeName);
      _likes[recipeName] = ((_likes[recipeName] ?? 0) - 1).clamp(0, 999999);
    } else {
      _likedByMe.add(recipeName);
      _likes[recipeName] = (_likes[recipeName] ?? 0) + 1;
    }
    notifyListeners();
  }

  // เพิ่มคอมเมนต์หลัก
  void addComment(String recipeName, String text) {
    if (text.trim().isEmpty) return;

    final userName = UserProfileStore.name.isNotEmpty ? UserProfileStore.name : 'ผู้ใช้งาน';

    _comments.putIfAbsent(recipeName, () => []);
    _comments[recipeName]!.add(
      CommentModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        authorName: userName,
        text: text.trim(),
      ),
    );

    notifyListeners();
  }

  // เพิ่มคอมเมนต์ตอบกลับ (Reply)
  void addReply(String recipeName, String parentCommentId, String text) {
    if (text.trim().isEmpty) return;

    final userName = UserProfileStore.name.isNotEmpty ? UserProfileStore.name : 'ผู้ใช้งาน';
    final list = _comments[recipeName];
    if (list == null) return;

    for (var comment in list) {
      if (comment.id == parentCommentId) {
        comment.replies.add(
          CommentModel(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            authorName: userName,
            text: text.trim(),
          ),
        );
        notifyListeners();
        break;
      }
    }
  }

  // กดไลค์คอมเมนต์
  void toggleCommentLike(String recipeName, String commentId) {
    final list = _comments[recipeName];
    if (list == null) return;

    for (var comment in list) {
      if (comment.id == commentId) {
        if (comment.isLikedByMe) {
          comment.isLikedByMe = false;
          comment.likes = (comment.likes - 1).clamp(0, 99999);
        } else {
          comment.isLikedByMe = true;
          comment.likes += 1;
        }
        notifyListeners();
        break;
      }
      // ตรวจสอบในส่วนของ Reply ด้วย
      for (var reply in comment.replies) {
        if (reply.id == commentId) {
          if (reply.isLikedByMe) {
            reply.isLikedByMe = false;
            reply.likes = (reply.likes - 1).clamp(0, 99999);
          } else {
            reply.isLikedByMe = true;
            reply.likes += 1;
          }
          notifyListeners();
          break;
        }
      }
    }
  }
}