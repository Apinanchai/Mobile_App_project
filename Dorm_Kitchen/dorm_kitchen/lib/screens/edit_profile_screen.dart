import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'user_avatar.dart';
import 'user_profile_store.dart';
import '../services/api.dart';

class EditProfileScreen extends StatefulWidget {
  final String currentName;
  final String currentBio;

  const EditProfileScreen({
    super.key,
    required this.currentName,
    required this.currentBio,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const Color primary = Color(0xFFC65A2B);
  static const Color background = Color(0xFFFAF6F0);
  static const Color textColor = Color(0xFF302B27);
  static const Color secondary = Color(0xFF81776D);
  static const Color border = Color(0xFFE5DDD3);

  final _formKey = GlobalKey<FormState>(); // เพิ่ม Key สำหรับตรวจสอบสถานะฟอร์ม

  late TextEditingController nameController;
  late TextEditingController bioController;

  static const int _maxImageBytes = 5 * 1024 * 1024; // 5 MB
  static const List<String> _allowedExt = ['jpg', 'jpeg', 'png'];

  final ImagePicker _picker = ImagePicker();

  // รูปที่กำลังแก้ไข (ยังไม่บันทึกจนกว่าจะกด "บันทึกโปรไฟล์")
  Uint8List? _avatarBytes = UserProfileStore.avatarBytes;
  bool _avatarChanged = false;
  bool _saving = false;

  /// รูปเดิมบน server (แสดงจนกว่าจะเปลี่ยน/ลบ)
  String? get _currentAvatarUrl => _avatarChanged ? null : UserProfileStore.avatarUrl;

  bool get _hasAvatar => _avatarBytes != null || _currentAvatarUrl != null;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.currentName);
    bioController = TextEditingController(text: widget.currentBio);
  }

  @override
  void dispose() {
    nameController.dispose();
    bioController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Form(
                  // ครอบฟอร์มด้วย Form Widget
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(context),
                      const SizedBox(height: 24),
                      _buildProfileAvatarSection(),
                      const SizedBox(height: 24),
                      _buildLabel('ชื่อที่แสดง *'),
                      _buildTextField(
                        controller: nameController,
                        hintText: 'ชื่อที่เพื่อน ๆ เห็นบนสูตรอาหารของคุณ',
                        validator: (value) {
                          // เงื่อนไขเช็คค่าว่างหรือเคาะ Spacebar เปล่าๆ
                          if (value == null || value.trim().isEmpty) {
                            return 'กรุณากรอกชื่อที่แสดง (ห้ามเว้นว่างหรือเคาะเว้นวรรค)';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      _buildLabel('เกี่ยวกับฉัน'),
                      _buildTextField(
                        controller: bioController,
                        hintText: 'เด็กหอปี 2 ชอบเมนูง่าย ๆ ในงบไม่เกิน 40 บาท',
                        maxLines: 3,
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'ไม่เกิน 160 ตัวอักษร',
                        style: TextStyle(fontSize: 10, color: secondary),
                      ),
                      const SizedBox(height: 20),
                      _buildLabel('อีเมลบัญชี'),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFFEFECE6,
                          ), // ปรับพื้นหลังเป็นสีเทาหม่นโทนเข้ากับแอป
                          border: Border.all(color: border),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              UserProfileStore.email, // แสดงอีเมลจาก Store กลาง
                              style: TextStyle(
                                fontSize: 12,
                                color:
                                    secondary, // ใช้สีตัวหนังสือรองเพื่อให้ดูเป็นสถานะ Read-only
                              ),
                            ),
                            const Icon(
                              Icons.lock_outline,
                              size: 18,
                              color: secondary,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'อีเมลบัญชีแสดงเพื่ออ้างอิง ไม่แก้ไขในหน้านี้',
                        style: TextStyle(fontSize: 10, color: secondary),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'สิทธิ์: User · แก้ไขเองไม่ได้',
                        style: TextStyle(
                          fontSize: 11,
                          color: secondary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 30),
                      _buildActionButtons(context),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        InkWell(
          onTap: () => Navigator.pop(context),
          child: const Icon(Icons.arrow_back, size: 24, color: textColor),
        ),
        const SizedBox(width: 14),
        const Text(
          'แก้ไขโปรไฟล์',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
      ],
    );
  }

  // ---------- รูปโปรไฟล์ ----------

  bool get _canUseCamera =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) return; // ผู้ใช้ยกเลิก

      // ตรวจชนิดไฟล์ (ถ้ามีนามสกุล)
      final name = picked.name.toLowerCase();
      if (name.contains('.')) {
        final ext = name.split('.').last;
        if (!_allowedExt.contains(ext)) {
          _showMessage('รองรับเฉพาะไฟล์ JPG / PNG เท่านั้น');
          return;
        }
      }

      final bytes = await picked.readAsBytes();
      if (bytes.length > _maxImageBytes) {
        _showMessage('ไฟล์ใหญ่เกิน 5 MB กรุณาเลือกรูปอื่น');
        return;
      }

      if (!mounted) return;
      setState(() {
        _avatarBytes = bytes;
        _avatarChanged = true;
      });
    } catch (e) {
      _showMessage('ไม่สามารถเลือกรูปได้ กรุณาลองใหม่อีกครั้ง');
    }
  }

  void _removeAvatar() {
    setState(() {
      _avatarBytes = null;
      _avatarChanged = true;
    });
  }

  void _showAvatarOptions() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: background,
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
                  leading: const Icon(Icons.photo_library_outlined,
                      color: textColor),
                  title: const Text('เลือกจากคลังภาพ',
                      style: TextStyle(fontSize: 14, color: textColor)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickImage(ImageSource.gallery);
                  },
                ),
                if (_canUseCamera)
                  ListTile(
                    leading: const Icon(Icons.photo_camera_outlined,
                        color: textColor),
                    title: const Text('ถ่ายรูป',
                        style: TextStyle(fontSize: 14, color: textColor)),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _pickImage(ImageSource.camera);
                    },
                  ),
                if (_hasAvatar)
                  ListTile(
                    leading:
                        const Icon(Icons.delete_outline, color: Colors.red),
                    title: const Text('ลบรูปโปรไฟล์',
                        style: TextStyle(fontSize: 14, color: Colors.red)),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _removeAvatar();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildProfileAvatarSection() {
    final hasAvatar = _hasAvatar;
    final name = nameController.text.trim();

    return Row(
      children: [
        GestureDetector(
          onTap: _showAvatarOptions,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              UserAvatar(
                size: 72,
                fontSize: 28,
                bytes: _avatarBytes,
                url: _currentAvatarUrl,
                letter: name.isNotEmpty ? name[0] : 'W',
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: background, width: 2),
                  ),
                  child: const Icon(
                    Icons.photo_camera,
                    size: 13,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox(
                    height: 38,
                    child: OutlinedButton(
                      onPressed: _showAvatarOptions,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        hasAvatar ? 'เปลี่ยนรูปโปรไฟล์' : 'เพิ่มรูปโปรไฟล์',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ),
                  ),
                  if (hasAvatar) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _removeAvatar,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: const Text(
                        'ลบรูป',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'JPG / PNG ไม่เกิน 5 MB',
                style: TextStyle(fontSize: 10, color: secondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    int maxLines = 1,
    String? Function(String?)? validator, // รองรับรับค่า Validator
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      validator: validator, // ผูก Validator เข้ากับ TextFormField
      style: const TextStyle(fontSize: 12, color: textColor),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: secondary, fontSize: 11),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary),
        ),
        errorBorder: OutlineInputBorder(
          //  กรอบสีแดงเมื่อเกิด Error
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          //  กรอบสีแดงตอนช่อง Error ถูกโฟกัส
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red),
        ),
        errorStyle: const TextStyle(fontSize: 10, color: Colors.red),
      ),
    );
  }

  /// PATCH /api/profile + อัปโหลด/ลบรูปโปรไฟล์
  Future<void> _save() async {
    // ตรวจสอบความถูกต้องของฟอร์มก่อนบันทึก
    if (!_formKey.currentState!.validate()) {
      return; // ถ้าชื่อว่างหรือเคาะเว้นวรรค จะหยุดและแสดงกรอบแดง
    }
    setState(() => _saving = true);
    try {
      await ProfileApi.update(
        displayName: nameController.text.trim(),
        bio: bioController.text.trim(),
      );
      if (_avatarChanged) {
        final bytes = _avatarBytes;
        if (bytes != null) {
          await ProfileApi.uploadAvatar(bytes);
        } else {
          await ProfileApi.removeAvatar();
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage(e is ApiException ? e.firstDetail : 'บันทึกไม่สำเร็จ กรุณาลองใหม่');
      return;
    }
    if (!mounted) return;
    // ส่งสัญญาณกลับไปบอกหน้าก่อนหน้าให้รีเฟรช และปิดหน้าแก้ไขโปรไฟล์
    Navigator.pop(context, true);
  }

  Widget _buildActionButtons(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: _saving ? null : _save,
            style: ElevatedButton.styleFrom(
              backgroundColor: primary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'บันทึกโปรไฟล์',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton(
            onPressed: () => Navigator.pop(context),
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              side: const BorderSide(color: border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'ยกเลิก',
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
