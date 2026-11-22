import 'package:flutter/material.dart';
import 'login_screen.dart';
import '../services/api.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();

  final TextEditingController _emailController = TextEditingController();

  final TextEditingController _passwordController = TextEditingController();

  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _loading = false;

  static const Color primaryColor = Color(0xFFC65A2B);
  static const Color backgroundColor = Color(0xFFFAF6F0);
  static const Color textColor = Color(0xFF302B27);
  static const Color secondaryColor = Color(0xFF81776D);
  static const Color borderColor = Color(0xFFE5DDD3);

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  InputDecoration _inputDecoration({required String hint, Widget? suffixIcon}) {
    return InputDecoration(
      hintText: hint,

      hintStyle: const TextStyle(color: secondaryColor, fontSize: 19),

      filled: true,
      fillColor: Colors.white,

      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 21),

      suffixIcon: suffixIcon,

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: borderColor, width: 1.3),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: primaryColor, width: 1.5),
      ),

      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: Colors.red),
      ),

      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: Colors.red),
      ),
    );
  }

  Widget _buildLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.bold,
        color: textColor,
      ),
    );
  }

  /// POST /api/auth/register แล้วเข้าสู่ระบบให้เลย
  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _loading = true);
    try {
      await Session.register(
        displayName: _nameController.text.trim(),
        email: _emailController.text.trim().toLowerCase(),
        password: _passwordController.text,
        confirmPassword: _confirmPasswordController.text,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      // เช่น ACCOUNT_EXISTS: "อีเมลนี้มีบัญชีอยู่แล้ว"
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(e is ApiException ? e.firstDetail : 'สมัครสมาชิกไม่สำเร็จ'),
        ));
      return;
    }
    if (!mounted) return;

    // สมัครเสร็จ → ไปหน้า Login (กรอกอีเมลไว้ให้) ให้ผู้ใช้เข้าสู่ระบบเอง
    // ตั้งชื่อ route ให้ URL บนเว็บเปลี่ยนเป็น /login (ไม่ค้างที่ /register)
    final email = _emailController.text.trim().toLowerCase();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/login'),
        builder: (context) => LoginScreen(
          initialEmail: email,
          notice: 'สมัครสมาชิกสำเร็จ กรุณาเข้าสู่ระบบด้วยอีเมลและรหัสผ่านที่ตั้งไว้',
        ),
      ),
      (route) => route.isFirst, // เหลือหน้า Welcome ไว้ข้างหลัง กดย้อนกลับได้
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),

          child: Form(
            key: _formKey,

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                // Back button and heading
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton(
                      onPressed: () {
                        Navigator.pushNamedAndRemoveUntil(
                          context,
                          '/',
                          (route) => false,
                        );
                      },

                      icon: const Icon(Icons.arrow_back, size: 29),

                      color: textColor,
                      padding: EdgeInsets.zero,

                      constraints: const BoxConstraints(
                        minWidth: 42,
                        minHeight: 45,
                      ),
                    ),

                    const SizedBox(width: 14),

                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,

                        children: [
                          Text(
                            'มาเป็นเพื่อนร่วมครัว',
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),

                          SizedBox(height: 4),

                          Text(
                            'สร้างบัญชีใหม่ · สำหรับผู้ใช้ทั่วไป',
                            style: TextStyle(
                              fontSize: 20,
                              color: secondaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 38),

                // Description
                const Text(
                  'เก็บเมนูที่ชอบ แล้วแชร์สูตรง่าย ๆ '
                  'ของคุณให้เพื่อนเด็กหอ',
                  style: TextStyle(
                    fontSize: 20,
                    height: 1.6,
                    color: secondaryColor,
                  ),
                ),

                const SizedBox(height: 32),

                // Display name
                _buildLabel('ชื่อที่แสดง *'),

                const SizedBox(height: 12),

                TextFormField(
                  style: const TextStyle(fontSize: 19, color: textColor),
                  controller: _nameController,

                  textInputAction: TextInputAction.next,

                  decoration: _inputDecoration(hint: 'ชื่อของคุณ'),

                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'กรุณากรอกชื่อที่แสดง';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 10),

                const Text(
                  'ชื่อนี้จะแสดงเป็นเจ้าของสูตรอาหาร',
                  style: TextStyle(fontSize: 18, color: secondaryColor),
                ),

                const SizedBox(height: 32),

                // Email
                _buildLabel('อีเมล *'),

                const SizedBox(height: 12),

                TextFormField(
                  style: const TextStyle(fontSize: 19, color: textColor),
                  controller: _emailController,

                  keyboardType: TextInputType.emailAddress,

                  textInputAction: TextInputAction.next,

                  decoration: _inputDecoration(
                    hint: 'you@example.com',

                    suffixIcon: const Icon(
                      Icons.email_outlined,
                      color: secondaryColor,
                      size: 26,
                    ),
                  ),

                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'กรุณากรอกอีเมล';
                    }

                    if (!RegExp(
                      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                    ).hasMatch(value.trim())) {
                      return 'กรุณากรอกอีเมลให้ถูกต้อง';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 32),

                // Password
                _buildLabel('รหัสผ่าน *'),

                const SizedBox(height: 12),

                TextFormField(
                  style: const TextStyle(fontSize: 19, color: textColor),
                  controller: _passwordController,

                  obscureText: _obscurePassword,

                  textInputAction: TextInputAction.next,

                  decoration: _inputDecoration(
                    hint: 'กรอกรหัสผ่าน',

                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: secondaryColor,
                        size: 26,
                      ),

                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                  ),

                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'กรุณากรอกรหัสผ่าน';
                    }

                    if (value.length < 8) {
                      return 'รหัสผ่านต้องมีอย่างน้อย 8 ตัวอักษร';
                    }

                    if (!RegExp(r'[A-Za-z]').hasMatch(value) ||
                        !RegExp(r'[0-9]').hasMatch(value)) {
                      return 'กรุณาผสมตัวอักษรภาษาอังกฤษและตัวเลข';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 10),

                const Text(
                  'อย่างน้อย 8 ตัวอักษร ผสมตัวอักษรและตัวเลข',
                  style: TextStyle(fontSize: 18, color: secondaryColor),
                ),

                const SizedBox(height: 32),

                // Confirm password
                _buildLabel('ยืนยันรหัสผ่าน *'),

                const SizedBox(height: 12),

                TextFormField(
                  style: const TextStyle(fontSize: 19, color: textColor),
                  controller: _confirmPasswordController,

                  obscureText: _obscureConfirmPassword,

                  decoration: _inputDecoration(
                    hint: 'กรอกรหัสผ่านอีกครั้ง',

                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirmPassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: secondaryColor,
                        size: 26,
                      ),

                      onPressed: () {
                        setState(() {
                          _obscureConfirmPassword = !_obscureConfirmPassword;
                        });
                      },
                    ),
                  ),

                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'กรุณายืนยันรหัสผ่าน';
                    }

                    if (value != _passwordController.text) {
                      return 'รหัสผ่านไม่ตรงกัน';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 24),

                // Register button (อยู่ข้างบน)
                SizedBox(
                  width: double.infinity,
                  height: 86,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _register,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 3,
                            ),
                          )
                        : const Text(
                            'สมัครสมาชิก',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),

                const SizedBox(height: 20),

                // Login button (อยู่ข้างล่าง)
                Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'มีบัญชีแล้ว? ',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w500,
                          color: textColor,
                        ),
                      ),
                      StatefulBuilder(
                        builder: (context, setStateHover) {
                          bool isHovered = false;
                          return MouseRegion(
                            onEnter: (_) =>
                                setStateHover(() => isHovered = true),
                            onExit: (_) =>
                                setStateHover(() => isHovered = false),
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: () {
                                Navigator.pushNamed(context, '/login');
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8.0,
                                  horizontal: 4.0,
                                ),
                                color: Colors.transparent,
                                child: const Text(
                                  'เข้าสู่ระบบ',
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w500,
                                    color: textColor,
                                    decoration:
                                        TextDecoration.underline, // ขีดเส้นใต้
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
