// ตัวอย่าง Widget test ของแอป Dorm Kitchen (3 ตัวอย่าง)
//
// รันด้วยคำสั่ง:  flutter test test/example_widget_test.dart
//
// ทุกเทสมี 3 ขั้นเหมือนกัน
//   1) สร้างหน้าจอ      → tester.pumpWidget(...)
//   2) ทำอะไรบางอย่าง   → tester.enterText / tester.tap แล้ว tester.pumpAndSettle()
//   3) ตรวจผล          → expect(find.xxx, findsOneWidget / findsNothing)
//
// เทสไม่ได้ต่อ backend จริง แต่ใช้ "server ปลอม" (MockClient)
// ที่เราเขียนเองว่าถ้าแอปเรียก URL ไหน ให้ตอบ JSON อะไรกลับไป

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:dorm_kitchen/screens/login_screen.dart';
import 'package:dorm_kitchen/screens/recipe_detail_screen.dart';
import 'package:dorm_kitchen/services/api.dart';

// ───────────── ตัวช่วย: server ปลอม ─────────────

/// สร้าง server ปลอมจากตาราง "METHOD /path" → JSON ที่จะตอบ
/// เช่น {'GET /recipes/1': {...}}  ถ้าเรียก URL ที่ไม่ได้กำหนดไว้ จะตอบ 404
MockClient fakeServer(Map<String, Object> routes, {Map<String, int> status = const {}}) {
  return MockClient((http.Request req) async {
    // ตัด /api ข้างหน้าออก เหลือแค่ path เช่น /recipes/1
    final path = req.url.path.replaceFirst('/api', '');
    final key = '${req.method} $path';
    final body = routes[key];
    if (body == null) {
      return http.Response(
        jsonEncode({'error': {'code': 'NOT_FOUND', 'message': 'ไม่พบ $key'}}),
        404,
      );
    }
    return http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status[key] ?? 200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
}

/// สูตรอาหาร 1 สูตร ในรูปแบบเดียวกับที่ backend ส่งมา
Map<String, dynamic> recipeJson({required bool isOwner}) => {
      'id': 1,
      'title': 'ข้าวไข่ข้นไมโครเวฟ',
      'description': 'ไข่นุ่ม ๆ ราดข้าว',
      'imageUrl': null,
      'cookTimeMin': 10,
      'costBaht': 35,
      'servings': 1,
      'isEasy': true,
      'category': {'id': 1, 'code': 'rice', 'name': 'จานข้าว'},
      'equipment': [
        {'id': 1, 'code': 'microwave', 'name': 'ไมโครเวฟ'},
      ],
      'author': {'id': 3, 'username': 'meepooh', 'displayName': 'Meepooh', 'avatarUrl': null},
      'isOwner': isOwner,
      'isFavorite': false,
      'likeCount': 4,
      'isLiked': false,
      'commentCount': 2,
      'createdAt': '2026-10-28T05:00:00.000Z',
      'ingredients': [
        {'name': 'ข้าวสวย', 'amount': '1 ถ้วย'},
      ],
      'steps': [
        {'stepNo': 1, 'title': 'ผสมไข่', 'instruction': 'ตีไข่ให้เข้ากัน'},
      ],
    };

void main() {
  // ก่อนแต่ละเทส: ล้างการ login ค้างจากเทสก่อนหน้า
  setUp(() => Session.clear());

  // ───────────── ตัวอย่างที่ 1: ตรวจฟอร์ม (ไม่ต้องใช้ server) ─────────────
  testWidgets('Login: กดเข้าสู่ระบบตอนยังไม่กรอกอะไร ต้องขึ้นข้อความเตือน',
      (WidgetTester tester) async {
    // 1) สร้างหน้า Login
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    // ตอนเปิดมาใหม่ ๆ ต้องยังไม่มีกล่องแดง
    expect(find.text('ยังเข้าสู่ระบบไม่ได้'), findsNothing);

    // 2) เลื่อนจอให้เห็นปุ่ม แล้วกด "เข้าสู่ระบบ"
    final loginButton = find.widgetWithText(ElevatedButton, 'เข้าสู่ระบบ');
    await tester.ensureVisible(loginButton);
    await tester.tap(loginButton);
    await tester.pump(); // ให้หน้าจอวาดใหม่หลังกด

    // 3) ต้องขึ้นกล่องแดง + ข้อความใต้ช่องอีเมลและรหัสผ่าน
    expect(find.text('ยังเข้าสู่ระบบไม่ได้'), findsOneWidget);
    expect(find.text('กรุณากรอกอีเมล'), findsOneWidget);
    expect(find.text('กรุณากรอกรหัสผ่าน'), findsOneWidget);
  });

  // ───────────── ตัวอย่างที่ 2: ใช้ server ปลอม (รหัสผ่านผิด) ─────────────
  testWidgets('Login: รหัสผ่านผิด ต้องขึ้นข้อความให้ตรวจสอบอีเมลและรหัสผ่าน',
      (WidgetTester tester) async {
    // ให้ server ปลอมตอบ 401 เหมือน backend จริงตอนรหัสผิด
    ApiClient.client = fakeServer(
      {
        'POST /auth/login': {
          'error': {'code': 'INVALID_CREDENTIALS', 'message': 'รหัสผ่านไม่ถูกต้อง'},
        },
      },
      status: {'POST /auth/login': 401},
    );

    // 1) สร้างหน้า Login
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    // 2) พิมพ์อีเมล + รหัสผ่าน แล้วกดปุ่ม
    await tester.enterText(find.byType(TextFormField).at(0), 'chanan@lamduan.mfu.ac.th');
    await tester.enterText(find.byType(TextFormField).at(1), 'wrongpass1');
    final loginButton = find.widgetWithText(ElevatedButton, 'เข้าสู่ระบบ');
    await tester.ensureVisible(loginButton);
    await tester.tap(loginButton);
    await tester.pumpAndSettle(); // รอจน "server" ตอบ และหน้าจอนิ่ง

    // 3) ยังอยู่หน้า Login และขึ้นข้อความเตือน
    expect(find.text('ยังเข้าสู่ระบบไม่ได้'), findsOneWidget);
    expect(find.text('กรุณาตรวจสอบอีเมลและรหัสผ่าน แล้วลองอีกครั้ง'), findsOneWidget);
    expect(Session.isLoggedIn, isFalse);
  });

  // ───────────── ตัวอย่างที่ 3: สิทธิ์ของเจ้าของสูตร ─────────────
  // เทสเดียวกันรัน 2 แบบ: สูตรของเรา vs สูตรของคนอื่น
  for (final isOwner in [true, false]) {
    testWidgets(
        'Recipe Detail: ${isOwner ? 'สูตรของเรา ต้องมีปุ่มแก้ไข/ลบ' : 'สูตรของคนอื่น ต้องไม่มีปุ่มแก้ไข/ลบ แต่มีธงรายงาน'}',
        (WidgetTester tester) async {
      // server ปลอมตอบรายละเอียดสูตร โดยบอกว่าเราเป็นเจ้าของหรือไม่
      ApiClient.client = fakeServer({
        'GET /recipes/1': {'data': recipeJson(isOwner: isOwner)},
      });

      // 1) เปิดหน้ารายละเอียดสูตร id = 1
      await tester.pumpWidget(const MaterialApp(
        home: RecipeDetailScreen(recipe: {'id': '1', 'name': 'ข้าวไข่ข้นไมโครเวฟ'}),
      ));
      // 2) รอให้โหลดสูตรจาก "server" เสร็จ
      await tester.pumpAndSettle();

      // 3) ตรวจผล
      expect(find.text('ข้าวสวย'), findsOneWidget); // วัตถุดิบโหลดมาแล้ว
      if (isOwner) {
        expect(find.text('แก้ไขสูตรอาหาร'), findsOneWidget);
        expect(find.text('ลบสูตรของฉัน'), findsOneWidget);
        expect(find.byIcon(Icons.flag), findsNothing); // รายงานสูตรตัวเองไม่ได้
      } else {
        expect(find.text('แก้ไขสูตรอาหาร'), findsNothing);
        expect(find.text('ลบสูตรของฉัน'), findsNothing);
        expect(find.byIcon(Icons.flag), findsOneWidget);
      }
    });
  }
}
