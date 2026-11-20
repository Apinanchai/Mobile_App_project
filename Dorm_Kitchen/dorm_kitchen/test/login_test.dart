// Widget test: หน้าเข้าสู่ระบบ (Login)
// รัน:  flutter test test/login_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dorm_kitchen/screens/admin_dashboard_screen.dart';
import 'package:dorm_kitchen/screens/home_feed_screen.dart';
import 'package:dorm_kitchen/screens/login_screen.dart';
import 'package:dorm_kitchen/services/api.dart';

import 'test_helpers.dart';

/// เปิดหน้า Login แล้วกรอกอีเมล / รหัสผ่าน
Future<void> fillLogin(WidgetTester tester, {String email = '', String password = ''}) async {
  await useTallScreen(tester);
  await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
  await tester.enterText(field('you@example.com'), email);
  await tester.enterText(field('กรอกรหัสผ่าน'), password);
}

/// กดปุ่ม "เข้าสู่ระบบ"
Future<void> pressLogin(WidgetTester tester) async {
  await tapVisible(tester, find.widgetWithText(ElevatedButton, 'เข้าสู่ระบบ'));
}

const wrongCredentials = 'กรุณาตรวจสอบอีเมลและรหัสผ่าน แล้วลองอีกครั้ง';

void main() {
  setUp(() => Session.clear());

  testWidgets('ไม่กรอกอะไรเลย → กล่องแดง + "กรุณากรอกอีเมล" + "กรุณากรอกรหัสผ่าน"', (tester) async {
    await useTallScreen(tester);
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    // ตอนเปิดมาใหม่ ๆ ต้องยังไม่มีกล่องแดง
    expect(find.text('ยังเข้าสู่ระบบไม่ได้'), findsNothing);

    await pressLogin(tester);
    await tester.pump();

    expect(find.text('ยังเข้าสู่ระบบไม่ได้'), findsOneWidget);
    expect(find.text('กรุณากรอกอีเมล'), findsOneWidget);
    expect(find.text('กรุณากรอกรหัสผ่าน'), findsOneWidget);
  });

  testWidgets('อีเมลไม่มี @ → "กรุณากรอกอีเมลให้ครบ เช่น ploy@example.com"', (tester) async {
    await fillLogin(tester, email: 'ploy.example.com', password: 'abc12345');
    await pressLogin(tester);
    await tester.pump();

    expect(find.text('กรุณากรอกอีเมลให้ครบ เช่น ploy@example.com'), findsOneWidget);
    expect(find.text('กรุณากรอกรหัสผ่านอย่างน้อย 8 ตัวอักษร'), findsNothing);
  });

  testWidgets('รหัสผ่านสั้นกว่า 8 ตัว → "กรุณากรอกรหัสผ่านอย่างน้อย 8 ตัวอักษร"', (tester) async {
    await fillLogin(tester, email: 'chanan@lamduan.mfu.ac.th', password: 'abc12');
    await pressLogin(tester);
    await tester.pump();

    expect(find.text('กรุณากรอกรหัสผ่านอย่างน้อย 8 ตัวอักษร'), findsOneWidget);
    expect(find.text('กรุณากรอกอีเมลให้ครบ เช่น ploy@example.com'), findsNothing);
  });

  testWidgets('รหัสผ่านผิด (backend ตอบ 401) → ขึ้นข้อความให้ตรวจสอบ และไม่ได้เข้าระบบ', (tester) async {
    FakeServer({
      'POST /auth/login': {
        'error': {'code': 'INVALID_CREDENTIALS', 'message': 'รหัสผ่านไม่ถูกต้อง'},
      },
    }, status: {'POST /auth/login': 401})
      .install();

    await fillLogin(tester, email: 'chanan@lamduan.mfu.ac.th', password: 'wrongpass1');
    await pressLogin(tester);
    await tester.pumpAndSettle(); // รอ "server" ตอบ

    expect(find.text('ยังเข้าสู่ระบบไม่ได้'), findsOneWidget);
    expect(find.text(wrongCredentials), findsOneWidget);
    expect(Session.isLoggedIn, isFalse);
  });

  testWidgets('ต่อ server ไม่ได้ → บอกให้เปิด backend (ไม่ใช่บอกว่ารหัสผิด)', (tester) async {
    FakeServer({}, offline: true).install();

    await fillLogin(tester, email: 'chanan@lamduan.mfu.ac.th', password: 'Password123');
    await pressLogin(tester);
    await tester.pumpAndSettle();

    expect(find.textContaining('เชื่อมต่อเซิร์ฟเวอร์ไม่ได้'), findsOneWidget);
    expect(find.text(wrongCredentials), findsNothing);
    expect(Session.isLoggedIn, isFalse);
  });

  testWidgets('ผู้ใช้ทั่วไป login สำเร็จ → ส่งอีเมล/รหัสไป backend แล้วเข้าหน้า Home', (tester) async {
    final server = FakeServer({
      'POST /auth/login': {
        'data': {'token': 'fake-token', 'user': userJson()},
      },
      ...homeRoutes([recipeJson()]),
    })
      ..install();

    // พิมพ์ตัวใหญ่ปน → แอปต้องแปลงเป็นตัวเล็กก่อนส่ง
    await fillLogin(tester, email: 'Chanan@Lamduan.mfu.ac.th', password: 'Password123');
    await pressLogin(tester);
    await tester.pumpAndSettle();

    expect(server.find('POST', '/auth/login')!.body, {
      'identifier': 'chanan@lamduan.mfu.ac.th',
      'password': 'Password123',
    });
    expect(Session.isLoggedIn, isTrue);
    expect(find.text('สวัสดี Chanan 👋'), findsOneWidget);
    expect(find.text('ข้าวไข่ข้นไมโครเวฟ'), findsOneWidget);
    // URL บนเว็บต้องเปลี่ยนเป็น /home (ไม่ค้างที่ /login)
    expect(ModalRoute.of(tester.element(find.byType(HomeFeedScreen)))!.settings.name, '/home');
  });

  testWidgets('Admin login สำเร็จ → เข้าหน้า Admin Dashboard (ไม่ใช่หน้า Home)', (tester) async {
    FakeServer({
      'POST /auth/login': {
        'data': {'token': 'fake-token', 'user': userJson(displayName: 'Admin', role: 'admin')},
      },
      'GET /admin/overview': {
        'data': {
          'totalRecipes': 6,
          'users': {'all': 7, 'user': 6, 'admin': 1},
          'reports': {'all': 0, 'open': 0, 'resolved': 0},
          'latestRecipes': [],
        },
      },
      'GET /admin/reports': {
        ...paged([]),
        'counts': {'all': 0, 'open': 0, 'resolved': 0},
      },
    })
      .install();

    await fillLogin(tester, email: 'admin@lamduan.mfu.ac.th', password: 'Password123');
    await pressLogin(tester);
    await tester.pumpAndSettle();

    expect(Session.isAdmin, isTrue);
    expect(find.text('สวัสดี, Admin'), findsOneWidget);
    expect(find.text('ADMIN'), findsWidgets);
    expect(find.textContaining('สวัสดี Admin'), findsNothing); // ไม่ได้ไปหน้า Home ของผู้ใช้
    expect(ModalRoute.of(tester.element(find.byType(AdminDashboardScreen)))!.settings.name, '/admin');
  });
}
