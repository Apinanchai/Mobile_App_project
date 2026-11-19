// Widget test: หน้ารายละเอียดสูตร — สิทธิ์ของเจ้าของสูตร
// รัน:  flutter test test/recipe_detail_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dorm_kitchen/screens/recipe_detail_screen.dart';
import 'package:dorm_kitchen/services/api.dart';

import 'test_helpers.dart';

void main() {
  setUp(() {
    Session.clear();
    loginAs();
  });

  // เทสเดียวกันรัน 2 แบบ: สูตรของเรา vs สูตรของคนอื่น
  for (final isOwner in [true, false]) {
    testWidgets(
        isOwner
            ? 'สูตรของเรา → มีปุ่มแก้ไข/ลบ และไม่มีธงรายงาน'
            : 'สูตรของคนอื่น → ไม่มีปุ่มแก้ไข/ลบ แต่มีธงแดงรายงาน', (tester) async {
      FakeServer({
        'GET /recipes/1': {'data': recipeJson(isOwner: isOwner)},
      }).install();

      await useTallScreen(tester);
      await tester.pumpWidget(const MaterialApp(
        home: RecipeDetailScreen(recipe: {'id': '1', 'name': 'ข้าวไข่ข้นไมโครเวฟ'}),
      ));
      await tester.pumpAndSettle(); // รอโหลดสูตรจาก "server"

      expect(find.text('ข้าวสวย'), findsOneWidget); // วัตถุดิบโหลดมาแล้ว
      if (isOwner) {
        expect(find.text('แก้ไขสูตรอาหาร'), findsOneWidget);
        expect(find.text('ลบสูตรของฉัน'), findsOneWidget);
        expect(find.byIcon(Icons.flag), findsNothing);
      } else {
        expect(find.text('แก้ไขสูตรอาหาร'), findsNothing);
        expect(find.text('ลบสูตรของฉัน'), findsNothing);
        expect(find.byIcon(Icons.flag), findsOneWidget);
      }
    });
  }
}
