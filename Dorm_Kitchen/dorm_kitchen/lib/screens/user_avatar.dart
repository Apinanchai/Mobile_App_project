import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'user_profile_store.dart';

/// วงกลมอวาตาร์กลางของแอป
/// - มีรูป -> แสดงรูป (ครอปเป็นวงกลม)
/// - ไม่มีรูป -> แสดงตัวอักษรตัวแรกของชื่อเหมือนเดิม
class UserAvatar extends StatelessWidget {
  final double size;
  final String letter;
  final Uint8List? bytes;

  /// รูปจาก backend (เช่น author.avatarUrl) — ใช้เมื่อไม่มี [bytes]
  final String? url;
  final Color backgroundColor;
  final Color textColor;
  final double? fontSize;

  const UserAvatar({
    super.key,
    required this.size,
    required this.letter,
    this.bytes,
    this.url,
    this.backgroundColor = const Color(0xFFF0EAE1),
    this.textColor = const Color(0xFF302B27),
    this.fontSize,
  });

  /// อวาตาร์ของผู้ใช้ที่ล็อกอินอยู่ (ดึงรูปจาก UserProfileStore)
  factory UserAvatar.me({
    Key? key,
    required double size,
    required String letter,
    Color backgroundColor = const Color(0xFFF0EAE1),
    double? fontSize,
  }) {
    return UserAvatar(
      key: key,
      size: size,
      letter: letter,
      bytes: UserProfileStore.avatarBytes,
      url: UserProfileStore.avatarUrl,
      backgroundColor: backgroundColor,
      fontSize: fontSize,
    );
  }

  Widget _letterWidget() {
    return Center(
      child: Text(
        letter,
        style: TextStyle(
          fontSize: fontSize ?? size * 0.4,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: backgroundColor, shape: BoxShape.circle),
      clipBehavior: Clip.antiAlias,
      child: bytes != null
          ? Image.memory(
              bytes!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => _letterWidget(),
            )
          : (url != null && url!.isNotEmpty)
              ? Image.network(
                  url!,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => _letterWidget(),
                )
              : _letterWidget(),
    );
  }
}
