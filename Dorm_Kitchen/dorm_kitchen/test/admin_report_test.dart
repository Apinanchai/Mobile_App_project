// Widget test: หน้ารายละเอียดรายงานของ Admin — ต้องแยก 4 ส่วนให้ชัด
//   ใครรายงาน / รายงานอะไร / ของใคร / รายงานเรื่องอะไร
// รัน:  flutter test test/admin_report_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dorm_kitchen/screens/admin_reports_screen.dart';
import 'package:dorm_kitchen/screens/report_store.dart';

import 'test_helpers.dart';

/// รายงานรูปแบบเดียวกับที่ backend ส่งมา (GET /api/admin/reports/:id)
Map<String, dynamic> reportJson({
  String targetType = 'comment',
  String typeLabel = 'ความคิดเห็น',
  String? snapshot = 'ใส่ชีสเพิ่มได้ไหมครับ',
  Map<String, dynamic>? owner = const {'id': 4, 'username': 'not', 'displayName': 'Not'},
  String category = 'user',
  String categoryLabel = 'ผู้ใช้งานมีพฤติกรรมไม่เหมาะสม',
  bool deleted = false,
}) =>
    {
      'id': 7,
      'reporter': {'id': 2, 'username': 'chanan', 'displayName': 'Chanan', 'email': 'chanan@lamduan.mfu.ac.th'},
      'target': {'type': targetType, 'typeLabel': typeLabel, 'snapshot': snapshot, 'owner': owner, 'deleted': deleted},
      'category': category,
      'categoryLabel': categoryLabel,
      'detail': 'ก่อกวนในคอมเมนต์หลายครั้งแล้ว',
      'subject': snapshot,
      'recipe': null,
      // ความคิดเห็นที่ยังอยู่ในระบบ (null = ถูกลบแล้ว หรือไม่ใช่รายงานความคิดเห็น)
      'comment': targetType == 'comment' && !deleted
          ? {
              'id': 5, 'text': snapshot, 'recipeId': 2, 'recipeTitle': 'ข้าวไข่ข้นนมสด', 'parentId': null,
              'author': owner,
            }
          : null,
      'status': 'open',
      'adminReply': null,
      'createdAt': '2026-11-22T09:00:00.000Z',
    };

Future<void> openDetail(WidgetTester tester, Map<String, dynamic> json) async {
  await useTallScreen(tester);
  await tester.pumpWidget(MaterialApp(
    home: AdminReportDetailScreen(report: ReportItem.fromJson(json)),
  ));
  await tester.pump();
}

void main() {
  testWidgets('รายงานความคิดเห็น → แสดงผู้รายงาน / ความคิดเห็นที่ถูกรายงาน / เจ้าของ / เหตุผล แยกกัน', (tester) async {
    await openDetail(tester, reportJson());

    expect(find.text('รายงานความคิดเห็น'), findsOneWidget);

    // 1) ใครรายงาน
    expect(find.text('ผู้รายงาน'), findsOneWidget);
    expect(find.textContaining('Chanan (chanan@lamduan.mfu.ac.th)'), findsOneWidget);
    // 2) รายงานอะไร (สำเนาข้อความคอมเมนต์)
    expect(find.text('รายงานอะไร'), findsOneWidget);
    expect(find.textContaining('"ใส่ชีสเพิ่มได้ไหมครับ"'), findsOneWidget);
    // 3) ของใคร
    expect(find.text('เจ้าของ'), findsOneWidget);
    expect(find.text('Not'), findsOneWidget);
    // 4) เรื่องอะไร
    expect(find.text('เหตุผลที่รายงาน'), findsOneWidget);
    expect(find.text('ผู้ใช้งานมีพฤติกรรมไม่เหมาะสม'), findsOneWidget);
    expect(find.text('ก่อกวนในคอมเมนต์หลายครั้งแล้ว'), findsOneWidget);
    // ยังไม่ถูกลบ → มีปุ่มไปดูความคิดเห็น
    expect(find.text('ดู / ลบความคิดเห็นที่ถูกรายงาน'), findsOneWidget);
    expect(find.textContaining('ถูกลบออกจากระบบแล้ว'), findsNothing);
  });

  testWidgets('คอมเมนต์ถูกลบไปแล้ว → ยังเห็นข้อความเดิมและบอกว่าถูกลบ', (tester) async {
    await openDetail(tester, reportJson(deleted: true));
    expect(find.textContaining('"ใส่ชีสเพิ่มได้ไหมครับ"'), findsOneWidget);
    expect(find.textContaining('ถูกลบออกจากระบบแล้ว'), findsWidgets);
  });

  testWidgets('แจ้งปัญหาของแอป → ไม่มีช่อง "เจ้าของ"', (tester) async {
    await openDetail(tester, reportJson(
      targetType: 'app', typeLabel: 'ตัวแอป (ไม่ผูกกับรายการใด)', snapshot: null, owner: null,
      category: 'bug', categoryLabel: 'แอปมีปัญหา / ใช้งานไม่ได้',
    ));
    expect(find.text('รายงานปัญหาการใช้งานแอป'), findsOneWidget);
    expect(find.text('เจ้าของ'), findsNothing);
    expect(find.text('แอปมีปัญหา / ใช้งานไม่ได้'), findsOneWidget);
  });
}
