import 'package:flutter/material.dart';
import 'admin_dashboard_screen.dart';
import 'home_feed_screen.dart';
import '../services/api.dart';

class LoginScreen extends StatefulWidget {
  /// กรอกอีเมลไว้ให้ล่วงหน้า (เช่น หลังสมัครสมาชิก)
  final String? initialEmail;

  /// ข้อความแจ้งสีเขียวด้านบนฟอร์ม (เช่น "สมัครสมาชิกสำเร็จ ...")
  final String? notice;

  const LoginScreen({super.key, this.initialEmail, this.notice});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _emailController = TextEditingController();

  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _showLoginError = false;
  bool _loading = false;

  static const String _wrongCredentials =
      'กรุณาตรวจสอบอีเมลและรหัสผ่าน แล้วลองอีกครั้ง';
  String _errorMessage = _wrongCredentials;

  static const Color primaryColor = Color(0xFFC65A2B);
  static const Color backgroundColor = Color(0xFFFAF6F0);
  static const Color textColor = Color(0xFF302B27);
  static const Color secondaryColor = Color(0xFF81776D);
  static const Color borderColor = Color(0xFFE5DDD3);
  static const Color errorColor = Color(0xFFC43D2B);
  static const Color errorBackground = Color(0xFFFBEAE6);

  @override
  void initState() {
    super.initState();
    if (widget.initialEmail != null) _emailController.text = widget.initialEmail!;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// POST /api/auth/login → admin ไปหน้า Admin Dashboard, ผู้ใช้ทั่วไปไปหน้าหลัก
  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) {
      setState(() {
        _errorMessage = _wrongCredentials;
        _showLoginError = true;
      });
      return;
    }

    setState(() => _loading = true);
    final AppUser user;
    try {
      user = await Session.login(
        _emailController.text.trim().toLowerCase(),
        _passwordController.text,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _showLoginError = true;
        // รหัสผิด (401) ใช้ข้อความเดิม · ต่อ server ไม่ได้ / โดนจำกัดครั้ง แสดงข้อความจาก server
        _errorMessage = (e is ApiException && e.status != 401)
            ? e.message
            : _wrongCredentials;
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _showLoginError = false;
    });

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        // ตั้งชื่อ route ให้ URL บนเว็บเปลี่ยนตามหน้า (ไม่ค้างที่ /login)
        settings: RouteSettings(name: user.isAdmin ? '/admin' : '/home'),
        builder: (context) =>
            user.isAdmin ? const AdminDashboardScreen() : const HomeFeedScreen(),
      ),
      (route) => false,
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required Widget suffixIcon,
    bool hasError = false,
  }) {
    return InputDecoration(
      hintText: hint,

      hintStyle: const TextStyle(color: secondaryColor, fontSize: 17),

      filled: true,
      fillColor: Colors.white,

      contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 21),

      suffixIcon: suffixIcon,

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide(
          color: hasError ? errorColor : borderColor,
          width: hasError ? 1.5 : 1.3,
        ),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: primaryColor, width: 1.5),
      ),

      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: errorColor, width: 1.5),
      ),

      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: errorColor, width: 1.5),
      ),

      errorStyle: const TextStyle(color: errorColor, fontSize: 15, height: 1.5),
    );
  }

  Widget _buildLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: textColor,
      ),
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
                            'กลับเข้าครัวกัน',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),

                          SizedBox(height: 4),

                          Text(
                            'เข้าสู่ระบบครัวเด็กหอ',
                            style: TextStyle(
                              fontSize: 17,
                              color: secondaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 38),

                // แจ้งเตือนสีเขียว เช่น หลังสมัครสมาชิกสำเร็จ (ซ่อนเมื่อมี error)
                if (widget.notice != null && !_showLoginError) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F4EA),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_outline, color: Color(0xFF2E7D4F), size: 30),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            widget.notice!,
                            style: const TextStyle(fontSize: 15, color: textColor),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // Login error alert
                if (_showLoginError) ...[
                  Container(
                    width: double.infinity,

                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 22,
                    ),

                    decoration: BoxDecoration(
                      color: errorBackground,
                      borderRadius: BorderRadius.circular(24),
                    ),

                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: errorColor,
                          size: 34,
                        ),

                        const SizedBox(width: 16),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,

                            children: [
                              const Text(
                                'ยังเข้าสู่ระบบไม่ได้',

                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),

                              const SizedBox(height: 8),

                              Text(
                                _errorMessage,

                                style: const TextStyle(
                                  fontSize: 17,
                                  height: 1.5,
                                  color: textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 34),
                ],

                // Email label
                _buildLabel('อีเมล'),

                const SizedBox(height: 14),

                // Email field
                TextFormField(
                  controller: _emailController,

                  keyboardType: TextInputType.emailAddress,

                  textInputAction: TextInputAction.next,

                  onChanged: (value) {
                    if (_showLoginError) {
                      setState(() {});
                    }
                  },

                  decoration: _inputDecoration(
                    hint: 'you@example.com',

                    hasError: _showLoginError,

                    suffixIcon: Icon(
                      _showLoginError
                          ? Icons.error_outline
                          : Icons.email_outlined,

                      color: _showLoginError ? errorColor : secondaryColor,

                      size: 27,
                    ),
                  ),

                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'กรุณากรอกอีเมล';
                    }

                    if (!RegExp(
                      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                    ).hasMatch(value.trim())) {
                      return 'กรุณากรอกอีเมลให้ครบ เช่น ploy@example.com';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 30),

                // Password label
                _buildLabel('รหัสผ่าน'),

                const SizedBox(height: 14),

                // Password field
                TextFormField(
                  controller: _passwordController,

                  obscureText: _obscurePassword,

                  onChanged: (value) {
                    if (_showLoginError) {
                      setState(() {});
                    }
                  },

                  decoration: _inputDecoration(
                    hint: 'กรอกรหัสผ่าน',

                    hasError: _showLoginError,

                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,

                        color: secondaryColor,
                        size: 27,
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
                      return 'กรุณากรอกรหัสผ่านอย่างน้อย 8 ตัวอักษร';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 36),

                // Try login again button
                SizedBox(
                  width: double.infinity,
                  height: 86,

                  child: ElevatedButton(
                    onPressed: _loading ? null : _login,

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
                            'เข้าสู่ระบบ',

                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),

                const SizedBox(height: 24),

                // Register link
                Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'ยังไม่มีบัญชี? ',
                        style: TextStyle(
                          fontSize: 18,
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
                                Navigator.pushNamed(context, '/register');
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8.0,
                                  horizontal: 4.0,
                                ),
                                color: Colors.transparent,
                                child: Text(
                                  'สมัครสมาชิก',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w500,
                                    color:
                                        textColor, // ใช้สีปกติ ไม่เปลี่ยนเป็นสีส้มตอน hover แล้ว
                                    decoration:
                                        TextDecoration.underline, // มีเส้นใต้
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

                // Information
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    const Icon(
                      Icons.info_outline,
                      color: secondaryColor,
                      size: 29,
                    ),

                    const SizedBox(width: 16),

                    const Expanded(
                      child: Text(
                        'ตรวจรูปแบบข้อมูลก่อนส่ง\n'
                        'และใช้ข้อความทั่วไปเมื่ออีเมลหรือรหัสผ่านไม่ตรงกัน',

                        style: TextStyle(
                          fontSize: 16,
                          height: 1.7,
                          color: secondaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
