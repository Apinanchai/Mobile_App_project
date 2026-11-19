// Widget test: หน้าหลัก (HomeFeedScreen)
// รัน:  flutter test test/home_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dorm_kitchen/screens/favorite_store.dart';
import 'package:dorm_kitchen/screens/home_feed_screen.dart';
import 'package:dorm_kitchen/screens/search_results_screen.dart';
import 'package:dorm_kitchen/services/api.dart';

import 'test_helpers.dart';

/// สูตรทั้งหมดในระบบ (หน้า Home เห็นทุกสูตร)
final allRecipes = [
  recipeJson(id: 1, title: 'ข้าวไข่ข้นไมโครเวฟ'),
  recipeJson(id: 2, title: 'มาม่าต้มยำนมสด', category: 'เส้น', equipment: 'หม้อไฟฟ้า'),
  recipeJson(id: 3, title: 'ไข่ตุ๋นถ้วยนม', category: 'ของว่าง', equipment: 'หม้อไฟฟ้า'),
];

/// server ปลอม: GET /recipes ไม่มี q → ทุกสูตร, มี q=ไข่ → เฉพาะสูตรที่มีไข่
FakeServer homeServer() => FakeServer({
      ...homeRoutes(allRecipes),
      'GET /recipes': (SentRequest r) {
        final q = r.query['q'] ?? '';
        if (q.isEmpty) return paged(allRecipes);
        return paged([
          for (final x in allRecipes)
            if ((x['title'] as String).contains(q)) x,
        ]);
      },
    })
      ..install();

Future<void> openHome(WidgetTester tester) async {
  await useTallScreen(tester);
  await tester.pumpWidget(const MaterialApp(home: HomeFeedScreen()));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    Session.clear();
    loginAs(); // Chanan
    FavoriteStore.clear();
  });

  testWidgets('แสดงข้อมูลหลัก: ชื่อแอป คำทักทาย คำถาม และช่องค้นหา', (tester) async {
    homeServer();
    await openHome(tester);

    expect(find.text('ครัวเด็กหอ'), findsOneWidget);
    expect(find.textContaining('สวัสดี Chanan'), findsOneWidget);
    expect(find.text('วันนี้ทำอะไรกินดี?'), findsOneWidget);
    expect(field('ค้นหาเมนูหรือวัตถุดิบ'), findsOneWidget);
  });

  testWidgets('แบนเนอร์งบ และหัวข้อรายการเมนู', (tester) async {
    homeServer();
    await openHome(tester);

    expect(find.text('อิ่มดี ในงบเด็กหอ'), findsOneWidget);
    expect(find.text('เมนูง่าย ๆ เริ่มต้น 25 บาท / จาน'), findsOneWidget);
    expect(find.text('เมนูง่าย ๆ สำหรับวันนี้'), findsOneWidget);
    // สูตรจาก server แสดงครบ 3 สูตร
    expect(find.text('3 สูตร'), findsOneWidget);
    for (final r in allRecipes) {
      expect(find.text(r['title'] as String), findsOneWidget);
    }
  });

  testWidgets('พิมพ์ "ไข่" แล้วกดไอคอนค้นหา → ไปหน้าผลลัพธ์ที่มีแต่สูตรไข่', (tester) async {
    final server = homeServer();
    await openHome(tester);

    // 1) พิมพ์คำค้นหา
    final searchBox = field('ค้นหาเมนูหรือวัตถุดิบ');
    await tester.enterText(searchBox, 'ไข่');

    // 2) กดไอคอนแว่นขยายที่อยู่ในช่องค้นหา
    await tester.tap(find.descendant(of: searchBox, matching: find.byIcon(Icons.search)));
    await tester.pumpAndSettle();

    // 3) อยู่หน้าผลการค้นหาแล้ว
    expect(find.byType(SearchResultsScreen), findsOneWidget);
    expect(find.text('ค้นหาสูตรอาหาร'), findsOneWidget);

    // 4) แอปส่งคำค้นไป backend จริง (GET /recipes?q=ไข่)
    expect(server.requests.any((r) => r.path == '/recipes' && r.query['q'] == 'ไข่'), isTrue);

    // 5) ผลลัพธ์มีแต่สูตรที่เกี่ยวกับไข่
    expect(find.text('พบ 2 สูตรสำหรับ "ไข่"'), findsOneWidget);
    expect(find.text('ข้าวไข่ข้นไมโครเวฟ'), findsOneWidget);
    expect(find.text('ไข่ตุ๋นถ้วยนม'), findsOneWidget);
    expect(find.text('มาม่าต้มยำนมสด'), findsNothing);
  });
}
