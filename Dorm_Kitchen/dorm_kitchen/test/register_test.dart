// Widget test: หน้าสมัครสมาชิก (Register)
// รัน:  flutter test test/register_test.dart
//
// แต่ละเทสกรอกช่องอื่นให้ "ถูก" ทั้งหมด แล้วทำผิดแค่ช่องเดียว
// เพื่อให้รู้แน่ว่าข้อความเตือนขึ้นเพราะช่องนั้นจริง

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dorm_kitchen/screens/login_screen.dart';
import 'package:dorm_kitchen/screens/register_screen.dart';
import 'package:dorm_kitchen/services/api.dart';

import 'test_helpers.dart';

/// เปิดหน้า Register แล้วกรอก 4 ช่อง (ค่าเริ่มต้นคือข้อมูลที่ถูกต้อง)
Future<void> fillRegister(
  WidgetTester tester, {
  String name = 'Ploy',
  String email = 'ploy@example.com',
  String password = 'abc12345',
  String? confirm,
}) async {
  await useTallScreen(tester);
  await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));
  await tester.enterText(field('ชื่อของคุณ'), name);
  await tester.enterText(field('you@example.com'), email);
  await tester.enterText(field('กรอกรหัสผ่าน'), password);
  await tester.enterText(field('กรอกรหัสผ่านอีกครั้ง'), confirm ?? password);
}

/// กดปุ่ม "สมัครสมาชิก"
Future<void> pressRegister(WidgetTester tester) async {
  await tapVisible(tester, find.widgetWithText(ElevatedButton, 'สมัครสมาชิก'));
  await tester.pump();
}

/// ข้อความเตือนทั้งหมดของฟอร์มนี้
const allErrors = [
  'กรุณากรอกชื่อที่แสดง',
  'กรุณากรอกอีเมลให้ถูกต้อง',
  'รหัสผ่านต้องมีอย่างน้อย 8 ตัวอักษร',
  'กรุณาผสมตัวอักษรภาษาอังกฤษและตัวเลข',
  'รหัสผ่านไม่ตรงกัน',
];

/// ต้องเจอ [expected] 1 อัน และต้องไม่เจอข้อความเตือนอื่นเลย
void expectOnlyError(String expected) {
  for (final msg in allErrors) {
    expect(find.text(msg), msg == expected ? findsOneWidget : findsNothing, reason: msg);
  }
}

void main() {
  setUp(() => Session.clear());

  testWidgets('ชื่อเป็นช่องว่างล้วน → "กรุณากรอกชื่อที่แสดง"', (tester) async {
    await fillRegister(tester, name: '     ');
    await pressRegister(tester);
    expectOnlyError('กรุณากรอกชื่อที่แสดง');
  });

  testWidgets('อีเมล ploy.example.com → "กรุณากรอกอีเมลให้ถูกต้อง"', (tester) async {
    await fillRegister(tester, email: 'ploy.example.com');
    await pressRegister(tester);
    expectOnlyError('กรุณากรอกอีเมลให้ถูกต้อง');
  });

  testWidgets('รหัสผ่านสั้นกว่า 8 ตัว → "รหัสผ่านต้องมีอย่างน้อย 8 ตัวอักษร"', (tester) async {
    await fillRegister(tester, password: 'abc123');
    await pressRegister(tester);
    expectOnlyError('รหัสผ่านต้องมีอย่างน้อย 8 ตัวอักษร');
  });

  testWidgets('รหัสผ่านมีแต่ตัวอักษร → "กรุณาผสมตัวอักษรภาษาอังกฤษและตัวเลข"', (tester) async {
    await fillRegister(tester, password: 'abcdefgh');
    await pressRegister(tester);
    expectOnlyError('กรุณาผสมตัวอักษรภาษาอังกฤษและตัวเลข');
  });

  testWidgets('รหัสผ่านมีแต่ตัวเลข → "กรุณาผสมตัวอักษรภาษาอังกฤษและตัวเลข"', (tester) async {
    await fillRegister(tester, password: '12345678');
    await pressRegister(tester);
    expectOnlyError('กรุณาผสมตัวอักษรภาษาอังกฤษและตัวเลข');
  });

  testWidgets('ยืนยันรหัสผ่านไม่ตรง → "รหัสผ่านไม่ตรงกัน"', (tester) async {
    await fillRegister(tester, password: 'abc12345', confirm: 'abc99999');
    await pressRegister(tester);
    expectOnlyError('รหัสผ่านไม่ตรงกัน');
  });

  testWidgets('กรอกถูกทุกช่อง → ส่งไป backend แล้วไปหน้า Login (ยังไม่เข้าระบบ)', (tester) async {
    final server = FakeServer({
      'POST /auth/register': {
        'data': {'token': 'fake-token', 'user': userJson(displayName: 'Ploy')},
      },
    }, status: {'POST /auth/register': 201})
      ..install();

    await fillRegister(tester);
    await pressRegister(tester);
    await tester.pumpAndSettle();

    // แอปส่งข้อมูลที่กรอกไปให้ backend ครบ
    final sent = server.find('POST', '/auth/register');
    expect(sent, isNotNull);
    expect(sent!.body, {
      'displayName': 'Ploy',
      'email': 'ploy@example.com',
      'password': 'abc12345',
      'confirmPassword': 'abc12345',
    });

    // ไปหน้า Login พร้อมข้อความสีเขียว และกรอกอีเมลไว้ให้แล้ว
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.textContaining('สมัครสมาชิกสำเร็จ'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'ploy@example.com'), findsOneWidget);

    // ยังไม่ได้เข้าระบบ (ต้อง login เอง)
    expect(Session.isLoggedIn, isFalse);
    expect(ApiClient.token, isNull);

    // URL บนเว็บต้องเป็น /login (ไม่ค้างที่ /register)
    final route = ModalRoute.of(tester.element(find.byType(LoginScreen)))!;
    expect(route.settings.name, '/login');
  });

  testWidgets('อีเมลซ้ำ (backend ตอบ 409) → ขึ้นข้อความจาก backend และยังอยู่หน้าเดิม', (tester) async {
    FakeServer({
      'POST /auth/register': {
        'error': {
          'code': 'ACCOUNT_EXISTS',
          'message': 'มีบัญชีนี้อยู่แล้ว',
          'details': {'email': 'อีเมลนี้ถูกใช้แล้ว'},
        },
      },
    }, status: {'POST /auth/register': 409})
      .install();

    await fillRegister(tester);
    await pressRegister(tester);
    await tester.pumpAndSettle();

    expect(find.text('อีเมลนี้ถูกใช้แล้ว'), findsOneWidget); // SnackBar
    expect(find.widgetWithText(ElevatedButton, 'สมัครสมาชิก'), findsOneWidget); // ยังอยู่หน้า Register
    expect(Session.isLoggedIn, isFalse);
  });
}
