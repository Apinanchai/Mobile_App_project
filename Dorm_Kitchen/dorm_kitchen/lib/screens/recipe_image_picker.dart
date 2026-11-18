import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// ผลลัพธ์การเลือกรูปอาหาร
/// - [bytes] != null  -> ผู้ใช้เลือกรูปใหม่
/// - [removed] == true -> ผู้ใช้กดลบรูปเดิมออก
class RecipeImageChoice {
  final Uint8List? bytes;
  final bool removed;

  const RecipeImageChoice.picked(Uint8List this.bytes) : removed = false;
  const RecipeImageChoice.removed() : bytes = null, removed = true;
}

/// ตัวช่วยเลือก/ถ่ายรูปอาหาร ใช้ร่วมกันทั้งหน้าเพิ่มสูตรและหน้าแก้ไขสูตร
class RecipeImagePicker {
  RecipeImagePicker._();

  static const int maxBytes = 5 * 1024 * 1024; // 5 MB
  static final ImagePicker _picker = ImagePicker();

  static const Color _background = Color(0xFFFAF6F0);
  static const Color _textColor = Color(0xFF302B27);

  static bool get _canUseCamera =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// ตรวจจากไบต์แรกของไฟล์ (JPG = FF D8 FF, PNG = 89 50 4E 47)
  /// แม่นกว่าดูนามสกุล โดยเฉพาะบนเว็บที่ชื่อไฟล์อาจไม่มีนามสกุล
  static bool _isJpgOrPng(Uint8List b) {
    if (b.length < 4) return false;
    final jpg = b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF;
    final png = b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47;
    return jpg || png;
  }

  static void _show(BuildContext context, String text) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// เปิดตัวเลือกรูป คืนค่า null ถ้าผู้ใช้ยกเลิกหรือเลือกไม่สำเร็จ
  static Future<RecipeImageChoice?> choose(
    BuildContext context, {
    required bool hasImage,
  }) async {
    // เว็บ/เดสก์ท็อปที่ยังไม่มีรูป ไม่มีตัวเลือกอื่น เปิดคลังภาพได้เลย
    if (!_canUseCamera && !hasImage) {
      return _pick(context, ImageSource.gallery);
    }

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: _textColor,
                  ),
                  title: const Text(
                    'เลือกจากคลังภาพ',
                    style: TextStyle(fontSize: 14, color: _textColor),
                  ),
                  onTap: () => Navigator.pop(sheetContext, 'gallery'),
                ),
                if (_canUseCamera)
                  ListTile(
                    leading: const Icon(
                      Icons.photo_camera_outlined,
                      color: _textColor,
                    ),
                    title: const Text(
                      'ถ่ายรูป',
                      style: TextStyle(fontSize: 14, color: _textColor),
                    ),
                    onTap: () => Navigator.pop(sheetContext, 'camera'),
                  ),
                if (hasImage)
                  ListTile(
                    leading: const Icon(Icons.delete_outline, color: Colors.red),
                    title: const Text(
                      'ลบรูปอาหาร',
                      style: TextStyle(fontSize: 14, color: Colors.red),
                    ),
                    onTap: () => Navigator.pop(sheetContext, 'remove'),
                  ),
              ],
            ),
          ),
        );
      },
    );

    if (action == null || !context.mounted) return null;
    switch (action) {
      case 'gallery':
        return _pick(context, ImageSource.gallery);
      case 'camera':
        return _pick(context, ImageSource.camera);
      case 'remove':
        return const RecipeImageChoice.removed();
    }
    return null;
  }

  static Future<RecipeImageChoice?> _pick(
    BuildContext context,
    ImageSource source,
  ) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 85,
      );
      if (picked == null) return null; // ผู้ใช้ยกเลิก

      final bytes = await picked.readAsBytes();

      if (!_isJpgOrPng(bytes)) {
        _show(context, 'รองรับเฉพาะไฟล์ JPG / PNG เท่านั้น');
        return null;
      }
      if (bytes.length > maxBytes) {
        _show(context, 'ไฟล์ใหญ่เกิน 5 MB กรุณาเลือกรูปอื่น');
        return null;
      }
      return RecipeImageChoice.picked(bytes);
    } catch (_) {
      _show(context, 'ไม่สามารถเลือกรูปได้ กรุณาลองใหม่อีกครั้ง');
      return null;
    }
  }
}
