
import 'package:flutter/material.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  static const Color primaryColor = Color(0xFFC65A2B);
  static const Color backgroundColor = Color(0xFFFAF6F0);
  static const Color textColor = Color(0xFF302B27);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              // Logo
              const Text(
                'ครัวเด็กหอ',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),

              const Text(
                'DORM KITCHEN',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 2,
                  color: Color(0xFF91877D),
                ),
              ),

              const SizedBox(height: 32),

              // Food illustration
              Container(
                width: double.infinity,
                height: 205,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0E8DC),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Center(
                  child: Container(
                    width: 220,
                    height: 145,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFDF8),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 185,
                          height: 112,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6F0E5),
                            borderRadius: BorderRadius.circular(100),
                          ),
                        ),
                        Positioned(
                          left: 55,
                          top: 40,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: const BoxDecoration(
                              color: Color(0xFFE9B64D),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 48,
                          top: 45,
                          child: Container(
                            width: 40,
                            height: 30,
                            decoration: BoxDecoration(
                              color: const Color(0xFFB98B60),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        const Positioned(
                          left: 105,
                          top: 34,
                          child: Icon(
                            Icons.eco,
                            color: Color(0xFF6D8B58),
                            size: 25,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 28),

              // Main heading
              const Text(
                'ห้องเล็ก ๆ\nก็มีมื้อดี ๆ ได้',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  height: 1.25,
                  color: textColor,
                ),
              ),

              const SizedBox(height: 14),

              // Description
              const Text(
                'รวมสูตรอาหาร ประหยัด และทำได้ไม่ยาก '
                'จากวัตถุดิบที่มีอยู่ในห้องของคุณ',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.7,
                  color: Color(0xFF81776D),
                ),
              ),

              const SizedBox(height: 18),

              // Features
              const Text(
                '🍳  สูตรอาหารง่าย ๆ  •  ประหยัด  •  ทำกินเอง',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF8B5B43),
                ),
              ),

              const SizedBox(height: 26),

              // Login button (ปุ่มบน)
SizedBox(
  width: double.infinity,
  height: 50,
  child: ElevatedButton(
    onPressed: () {
      Navigator.pushNamed(context, '/login');
    },
    style: ElevatedButton.styleFrom(
      backgroundColor: primaryColor,
      foregroundColor: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
    child: const Text(
      'มีบัญชีอยู่แล้ว · เข้าสู่ระบบ',
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.bold,
      ),
    ),
  ),
),

const SizedBox(height: 12),

// Register button (ปุ่มล่าง)
SizedBox(
  width: double.infinity,
  height: 50,
  child: OutlinedButton(
    onPressed: () {
      Navigator.pushNamed(context, '/register');
    },
    style: OutlinedButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: primaryColor,
      side: const BorderSide(
        color: Color(0xFFE5DDD3),
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
    child: const Text(
      'เริ่มใช้งาน / สมัครสมาชิก',
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
  ),
),

              const Center(
                child: Text(
                  'ค้นพบเมนูใหม่ ๆ ที่ทำได้ในทุกวัน',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: Color(0xFF9B9187),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
