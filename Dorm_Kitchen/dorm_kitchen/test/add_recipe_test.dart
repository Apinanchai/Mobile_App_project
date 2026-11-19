// Widget test: เพิ่มสูตรอาหาร (Add → วัตถุดิบและวิธีทำ → ตรวจสอบ → เผยแพร่)
// รัน:  flutter test test/add_recipe_test.dart
//
// แบ่งเป็น 3 เทส: A = หน้าแรก, B = หน้าวัตถุดิบ, C = ทั้งเส้นทางจนเผยแพร่และเห็นบนหน้า Home

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dorm_kitchen/screens/add_recipe_screen.dart';
import 'package:dorm_kitchen/screens/add_recipe_step_screen.dart';
import 'package:dorm_kitchen/services/api.dart';

import 'test_helpers.dart';

const recipeName = 'ไข่เจียวหอมกรอบ';

/// ปุ่มถัดไปของแต่ละหน้า
final nextOnInfo = find.text('ถัดไป · วัตถุดิบและวิธีทำ');
final nextOnSteps = find.text('ถัดไป · ตรวจสอบสูตร');

/// หน้า 1: กรอกชื่อ เวลา งบ จำนวนที่ (อุปกรณ์ "ไมโครเวฟ" และประเภท "จานข้าว" เลือกไว้ให้แล้ว)
Future<void> fillInfo(WidgetTester tester) async {
  await tester.enterText(field('เช่น ข้าวกะเพราไก่ไข่ดาว'), recipeName);
  await tester.enterText(field('เช่น 10'), '10');
  await tester.enterText(field('เช่น 35'), '25');
  await tester.enterText(field('เช่น 1'), '1');
}

/// หน้า 2: กรอกวัตถุดิบ 1 รายการ และขั้นตอน 1 ขั้น
Future<void> fillSteps(WidgetTester tester) async {
  await tester.enterText(field('ชื่อวัตถุดิบ'), 'ไข่ไก่');
  await tester.enterText(field('ปริมาณ'), '2 ฟอง');
  await tester.enterText(field('หัวข้อขั้นตอน'), 'ตีไข่');
  await tester.enterText(field('อธิบายวิธีทำ'), 'ตีไข่ให้ขึ้นฟูแล้วทอดในกระทะ');
}

void main() {
  setUp(() {
    Session.clear();
    // หน้า Review แสดงชื่อผู้เขียน และ Home ทักทายด้วยชื่อ → ต้องมีผู้ใช้ที่ login อยู่
    Session.current.value = AppUser.fromJson(userJson());
    ApiClient.token = 'fake-token';
  });

  // ───────────── เทส A: หน้าข้อมูลหลัก ─────────────
  testWidgets('A: กดถัดไปตอนยังไม่กรอก ต้องเตือน แล้วกรอกครบต้องไปหน้าวัตถุดิบ',
      (tester) async {
    await useTallScreen(tester);
    await tester.pumpWidget(const MaterialApp(home: AddRecipeScreen()));

    // 1) กดถัดไปโดยไม่กรอกอะไร
    await tapVisible(tester, nextOnInfo);
    await tester.pump();
    expect(find.text('กรุณากรอกชื่อสูตรอาหาร'), findsOneWidget);
    expect(find.text('กรุณากรอกข้อมูล'), findsNWidgets(3)); // เวลา / งบ / จำนวนที่
    expect(find.text('เพิ่มวัตถุดิบ'), findsNothing); // ยังอยู่หน้าเดิม

    // 2) กรอกครบแล้วกดถัดไป
    await fillInfo(tester);
    await tapVisible(tester, nextOnInfo);
    await tester.pumpAndSettle();
    expect(find.text('เพิ่มวัตถุดิบ'), findsOneWidget); // อยู่หน้าวัตถุดิบและวิธีทำแล้ว
  });

  // ───────────── เทส B: หน้าวัตถุดิบและวิธีทำ ─────────────
  testWidgets('B: กดถัดไปตอนยังไม่กรอกวัตถุดิบ ต้องเตือน แล้วกรอกครบต้องไปหน้าตรวจสอบ',
      (tester) async {
    await useTallScreen(tester);
    await tester.pumpWidget(const MaterialApp(
      home: AddRecipeStepScreen(recipeData: {
        'name': recipeName,
        'description': '',
        'equipment': ['ไมโครเวฟ'],
        'otherEquipment': '',
        'time': '10',
        'price': '25',
        'category': 'จานข้าว',
        'servings': '1',
        'image': null,
      }),
    ));

    // 1) กดถัดไปโดยไม่กรอก → SnackBar เตือน
    await tapVisible(tester, nextOnSteps);
    await tester.pump(); // เริ่มแสดง SnackBar
    await tester.pump(const Duration(milliseconds: 300)); // รอ animation เลื่อนขึ้น
    expect(find.text('กรุณากรอกวัตถุดิบและขั้นตอนให้ครบ'), findsOneWidget);

    // 2) กรอกครบแล้วกดถัดไป → หน้าตรวจสอบสูตร แสดงข้อมูลที่กรอก
    await fillSteps(tester);
    await tapVisible(tester, nextOnSteps);
    await tester.pumpAndSettle();
    expect(find.text('ตัวอย่างก่อนเผยแพร่'), findsOneWidget);
    expect(find.text(recipeName), findsWidgets);
    expect(find.text('ไข่ไก่'), findsOneWidget);
    expect(find.text('2 ฟอง'), findsOneWidget);
    expect(find.text('ตีไข่'), findsOneWidget);
  });

  // ───────────── เทส C: ทั้งเส้นทางจนเผยแพร่ ─────────────
  testWidgets('C: เพิ่มสูตรครบทุกหน้า → เผยแพร่ → backend ได้ข้อมูลถูก → เห็นสูตรบนหน้า Home',
      (tester) async {
    final created = recipeJson(id: 99, title: recipeName, isOwner: true);
    final server = FakeServer({
      'POST /recipes': {'data': created},
      // หลังเผยแพร่ แอปกลับหน้า Home ซึ่งโหลดรายการใหม่ → มีสูตรที่เพิ่งสร้าง
      ...homeRoutes([created, recipeJson()]),
    }, status: {'POST /recipes': 201})
      ..install();

    await useTallScreen(tester);
    await tester.pumpWidget(const MaterialApp(home: AddRecipeScreen()));

    // หน้า 1
    await fillInfo(tester);
    await tapVisible(tester, nextOnInfo);
    await tester.pumpAndSettle();

    // หน้า 2
    await fillSteps(tester);
    await tapVisible(tester, nextOnSteps);
    await tester.pumpAndSettle();

    // หน้า 3: ตรวจสอบรายละเอียด แล้วกดเผยแพร่ → ยืนยัน
    expect(find.text('ตัวอย่างก่อนเผยแพร่'), findsOneWidget);
    expect(find.text('ไข่ไก่'), findsOneWidget);
    await tapVisible(tester, find.text('เผยแพร่สูตรอาหาร').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ยืนยัน'));
    await tester.pumpAndSettle();

    // backend ได้รับข้อมูลสูตรถูกต้อง
    final sent = server.find('POST', '/recipes');
    expect(sent, isNotNull, reason: 'แอปต้องส่ง POST /recipes');
    expect(sent!.body, containsPair('title', recipeName));
    expect(sent.body, containsPair('cookTimeMin', 10));
    expect(sent.body, containsPair('costBaht', 25));
    expect(sent.body, containsPair('servings', 1));
    expect(sent.body, containsPair('categoryId', 1)); // จานข้าว
    expect(sent.body!['equipmentIds'], [1]); // ไมโครเวฟ
    expect(sent.body!['ingredients'], [
      {'name': 'ไข่ไก่', 'amount': '2 ฟอง'},
    ]);
    expect(sent.body!['steps'], [
      {'title': 'ตีไข่', 'instruction': 'ตีไข่ให้ขึ้นฟูแล้วทอดในกระทะ'},
    ]);

    // แจ้งว่าสำเร็จ และกลับมาหน้า Home ที่มีสูตรใหม่
    expect(find.text('เผยแพร่สูตรอาหารแล้ว'), findsOneWidget);
    expect(find.text('สวัสดี Chanan 👋'), findsOneWidget);
    expect(find.text(recipeName), findsOneWidget);
  });
}
