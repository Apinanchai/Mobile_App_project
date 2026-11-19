// Widget test: หน้าสูตรที่บันทึกไว้ (FavoritesScreen)
// รัน:  flutter test test/favorites_test.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dorm_kitchen/screens/favorite_store.dart';
import 'package:dorm_kitchen/screens/saved_favorite_screen.dart';
import 'package:dorm_kitchen/services/api.dart';

import 'test_helpers.dart';

/// สูตรที่บันทึกไว้ 3 เมนู
final savedRecipes = [
  recipeJson(id: 1, title: 'ข้าวไข่ข้นไมโครเวฟ', equipment: 'ไมโครเวฟ', isFavorite: true),
  recipeJson(id: 2, title: 'มาม่าต้มยำนมสด', category: 'เส้น', equipment: 'หม้อไฟฟ้า', isFavorite: true),
  recipeJson(id: 3, title: 'ไข่ตุ๋นถ้วยนม', category: 'ของว่าง', equipment: 'หม้อไฟฟ้า', isFavorite: true),
];

Future<void> openFavorites(WidgetTester tester) async {
  await useTallScreen(tester);
  await tester.pumpWidget(const MaterialApp(home: FavoritesScreen()));
}

void main() {
  setUp(() {
    Session.clear();
    loginAs();
    FavoriteStore.clear(); // ล้างรายการบันทึกค้างจากเทสก่อน
  });

  testWidgets('กำลังโหลดและยังไม่มีรายการ → แสดงวงกลมโหลด', (tester) async {
    final serverReply = Completer<void>(); // server จะยังไม่ตอบจนกว่าจะสั่ง
    FakeServer({'GET /favorites': paged(savedRecipes)}, holdUntil: serverReply.future).install();

    await openFavorites(tester);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('ยังไม่มีเมนูที่บันทึกไว้'), findsNothing);

    // ให้ server ตอบ แล้ววงกลมโหลดต้องหายไป
    serverReply.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('ข้าวไข่ข้นไมโครเวฟ'), findsOneWidget);
  });

  testWidgets('มีรายการบันทึก 3 เมนู → แสดงหัวข้อ และจำนวน "3 สูตร"', (tester) async {
    FakeServer({'GET /favorites': paged(savedRecipes)}).install();
    await openFavorites(tester);
    await tester.pumpAndSettle();

    expect(find.text('มื้อโปรดที่เก็บไว้'), findsOneWidget);
    // ข้อความจริงคือ "3 สูตร • พร้อมทำเมื่อคุณหิว" จึงใช้ textContaining
    expect(find.textContaining('3 สูตร'), findsOneWidget);
    for (final r in savedRecipes) {
      expect(find.text(r['title'] as String), findsOneWidget);
    }
  });

  testWidgets('ไม่มีรายการบันทึกเลย → "ยังไม่มีเมนูที่บันทึกไว้"', (tester) async {
    FakeServer({'GET /favorites': paged([])}).install();
    await openFavorites(tester);
    await tester.pumpAndSettle();

    expect(find.text('ยังไม่มีเมนูที่บันทึกไว้'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('ค้นหา "ไข่" → แสดงเฉพาะเมนูที่มีคำว่าไข่ในชื่อ', (tester) async {
    FakeServer({'GET /favorites': paged(savedRecipes)}).install();
    await openFavorites(tester);
    await tester.pumpAndSettle();

    await tester.enterText(field('ค้นหาเมนูหรือวัตถุดิบ'), 'ไข่');
    await tester.pump();

    expect(find.text('ข้าวไข่ข้นไมโครเวฟ'), findsOneWidget);
    expect(find.text('ไข่ตุ๋นถ้วยนม'), findsOneWidget);
    expect(find.text('มาม่าต้มยำนมสด'), findsNothing);
  });

  testWidgets('กด chip "ไมโครเวฟ" → แสดงเฉพาะเมนูไมโครเวฟ และ chip เป็นสีส้ม', (tester) async {
    FakeServer({'GET /favorites': paged(savedRecipes)}).install();
    await openFavorites(tester);
    await tester.pumpAndSettle();

    final chip = find.widgetWithText(ChoiceChip, 'ไมโครเวฟ');
    expect(tester.widget<ChoiceChip>(chip).selected, isFalse); // ก่อนกด

    await tester.tap(chip);
    await tester.pump();

    // เหลือแค่เมนูที่ใช้ไมโครเวฟ
    expect(find.text('ข้าวไข่ข้นไมโครเวฟ'), findsOneWidget);
    expect(find.text('มาม่าต้มยำนมสด'), findsNothing);
    expect(find.text('ไข่ตุ๋นถ้วยนม'), findsNothing);

    // chip ถูกเลือก และใช้สีส้ม #D95328
    final selected = tester.widget<ChoiceChip>(chip);
    expect(selected.selected, isTrue);
    expect(selected.selectedColor, const Color(0xFFD95328));
  });
}
