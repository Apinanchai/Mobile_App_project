// Widget test: หน้าโปรไฟล์ (UserProfileScreen)
// รัน:  flutter test test/profile_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dorm_kitchen/screens/user_profile_screen.dart';
import 'package:dorm_kitchen/services/api.dart';

import 'test_helpers.dart';

/// API ที่หน้าโปรไฟล์เรียกตอนเปิด: ข้อมูลเรา + สูตรของเรา
FakeServer profileServer() => FakeServer({
      'GET /profile': {
        'data': {
          'user': userJson(),
          'stats': {'recipeCount': 0, 'favoriteCount': 0},
        },
      },
      'GET /profile/recipes': paged([]),
    })
      ..install();

/// เปิดหน้าโปรไฟล์ (login ไว้แล้ว) และรอโหลดเสร็จ
Future<void> openProfile(WidgetTester tester) async {
  await useTallScreen(tester);
  await tester.pumpWidget(const MaterialApp(home: UserProfileScreen()));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    Session.clear();
    loginAs(); // Chanan / chanan@lamduan.mfu.ac.th / role user
  });

  testWidgets('แสดงข้อมูลผู้ใช้: ชื่อ อีเมล ป้าย USER สมาชิก และ "ครัวของ ชื่อ"', (tester) async {
    profileServer();
    await openProfile(tester);

    expect(find.text('Chanan'), findsOneWidget);
    expect(find.text('chanan@lamduan.mfu.ac.th'), findsOneWidget);
    expect(find.text('USER สมาชิก'), findsOneWidget);
    expect(find.text('ครัวของ Chanan'), findsOneWidget);
  });

  testWidgets('แก้ไขโปรไฟล์แล้วบันทึกโดยไม่กรอกชื่อ → เตือน และไม่ส่งไป backend', (tester) async {
    final server = profileServer();
    await openProfile(tester);

    // ไปหน้าแก้ไขโปรไฟล์
    await tapVisible(tester, find.text('แก้ไขโปรไฟล์'));
    await tester.pumpAndSettle();

    // ลบชื่อออก (ลองทั้งแบบว่าง และแบบเคาะเว้นวรรค ใช้แบบเว้นวรรคเพราะยากกว่า)
    await tester.enterText(field('ชื่อที่เพื่อน ๆ เห็นบนสูตรอาหารของคุณ'), '   ');
    await tapVisible(tester, find.text('บันทึกโปรไฟล์'));
    await tester.pump();

    expect(find.text('กรุณากรอกชื่อที่แสดง (ห้ามเว้นว่างหรือเคาะเว้นวรรค)'), findsOneWidget);
    expect(server.find('PATCH', '/profile'), isNull); // ไม่ได้บันทึก
    expect(find.text('บันทึกโปรไฟล์'), findsOneWidget); // ยังอยู่หน้าแก้ไข
  });

  testWidgets('กด Log out แล้วกดยกเลิก → ยังอยู่หน้าโปรไฟล์ และยังไม่ออกจากระบบ', (tester) async {
    final server = profileServer();
    await openProfile(tester);

    await tapVisible(tester, find.text('Log out'));
    await tester.pumpAndSettle();

    // กล่องยืนยันขึ้นมา
    expect(find.text('ออกจากระบบ'), findsOneWidget);
    expect(find.text('คุณต้องการออกจากระบบใช่หรือไม่?'), findsOneWidget);

    await tester.tap(find.text('ยกเลิก'));
    await tester.pumpAndSettle();

    // กล่องหายไป ยังอยู่หน้าเดิม และยัง login อยู่
    expect(find.text('คุณต้องการออกจากระบบใช่หรือไม่?'), findsNothing);
    expect(find.text('ครัวของ Chanan'), findsOneWidget);
    expect(Session.isLoggedIn, isTrue);
    expect(server.find('POST', '/auth/logout'), isNull);
  });
}
