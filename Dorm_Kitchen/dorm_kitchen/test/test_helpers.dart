// ตัวช่วยที่ใช้ร่วมกันในทุกไฟล์เทส (ไฟล์นี้ไม่ใช่เทส เพราะชื่อไม่ได้ลงท้ายด้วย _test)

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:dorm_kitchen/services/api.dart';

/// คำขอที่แอปส่งมาหา server ปลอม (เก็บไว้ตรวจทีหลังว่าส่งอะไรมา)
class SentRequest {
  final String method;
  final String path;
  final Map<String, String> query; // เช่น ?q=ไข่ → {'q': 'ไข่'}
  final Map<String, dynamic>? body;
  SentRequest(this.method, this.path, this.body, [this.query = const {}]);
}

/// server ปลอม: บอกว่า "METHOD /path" → ตอบ JSON อะไร (และ status อะไร)
/// ทุกคำขอที่เข้ามาจะถูกจดไว้ใน [requests]
///
/// คำตอบเป็นฟังก์ชันก็ได้ ถ้าอยากตอบต่างกันตาม query เช่น
///   'GET /recipes': (SentRequest r) => r.query['q'] == 'ไข่' ? ... : ...
class FakeServer {
  final Map<String, Object> routes;
  final Map<String, int> status;
  final List<SentRequest> requests = [];

  /// ถ้ากำหนด: server จะ "ค้าง" ไม่ตอบจนกว่า future นี้เสร็จ (ใช้เทสหน้าจอตอนกำลังโหลด)
  final Future<void>? holdUntil;

  /// true = จำลองว่าต่อ server ไม่ได้ (เน็ตหลุด / ไม่ได้เปิด backend)
  final bool offline;

  FakeServer(this.routes, {this.status = const {}, this.holdUntil, this.offline = false});

  /// คำขอแรกที่ตรงกับ method + path (null ถ้าแอปไม่เคยเรียก)
  SentRequest? find(String method, String path) {
    for (final r in requests) {
      if (r.method == method && r.path == path) return r;
    }
    return null;
  }

  /// สลับ ApiClient ให้คุยกับ server ปลอมนี้แทน backend จริง
  void install() {
    ApiClient.client = MockClient((http.Request req) async {
      final path = req.url.path.replaceFirst('/api', '');
      final key = '${req.method} $path';
      Map<String, dynamic>? body;
      if (req.body.isNotEmpty) {
        try {
          body = jsonDecode(req.body) as Map<String, dynamic>;
        } catch (_) {}
      }
      final sent = SentRequest(req.method, path, body, req.url.queryParameters);
      requests.add(sent);

      if (holdUntil != null) await holdUntil;
      if (offline) throw http.ClientException('Connection refused', req.url);

      final route = routes[key];
      final answer = route is Object Function(SentRequest) ? route(sent) : route;
      if (answer == null) {
        return http.Response.bytes(
          utf8.encode(jsonEncode({'error': {'code': 'NOT_FOUND', 'message': 'ไม่พบ $key'}})),
          404,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response.bytes(
        utf8.encode(jsonEncode(answer)),
        status[key] ?? 200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
  }
}

/// ผลลัพธ์แบบแบ่งหน้า เหมือน backend: { data: [...], pagination: {...} }
Map<String, dynamic> paged(List<Object> items) => {
      'data': items,
      'pagination': {'page': 1, 'limit': 50, 'total': items.length, 'totalPages': 1},
    };

/// ผู้ใช้ตัวอย่าง (รูปแบบเดียวกับ `user` จาก backend)
Map<String, dynamic> userJson({String displayName = 'Chanan', String role = 'user'}) => {
      'id': 2,
      'username': 'chanan',
      'email': 'chanan@lamduan.mfu.ac.th',
      'displayName': displayName,
      'bio': '',
      'avatarUrl': null,
      'role': role,
    };

/// สูตรตัวอย่าง (รูปแบบเดียวกับ backend)
Map<String, dynamic> recipeJson({
  int id = 1,
  String title = 'ข้าวไข่ข้นไมโครเวฟ',
  bool isOwner = false,
  String category = 'จานข้าว',
  String equipment = 'ไมโครเวฟ',
  bool isFavorite = false,
}) =>
    {
      'id': id,
      'title': title,
      'description': 'ไข่นุ่ม ๆ ราดข้าว',
      'imageUrl': null,
      'cookTimeMin': 10,
      'costBaht': 35,
      'servings': 1,
      'isEasy': true,
      'category': {'id': 1, 'code': 'rice', 'name': category},
      'equipment': [
        {'id': 1, 'code': 'microwave', 'name': equipment},
      ],
      'author': {'id': 2, 'username': 'chanan', 'displayName': 'Chanan', 'avatarUrl': null},
      // วัตถุดิบ/ขั้นตอน (มีเฉพาะ GET /recipes/:id แต่ใส่ไว้ก็ไม่เป็นไร)
      'ingredients': [
        {'name': 'ข้าวสวย', 'amount': '1 ถ้วย'},
      ],
      'steps': [
        {'stepNo': 1, 'title': 'ผสมไข่', 'instruction': 'ตีไข่ให้เข้ากัน'},
      ],
      'isOwner': isOwner,
      'isFavorite': isFavorite,
      'likeCount': 0,
      'isLiked': false,
      'commentCount': 0,
      'createdAt': '2026-11-19T05:00:00.000Z',
    };

/// API ที่หน้า Home เรียกตอนเปิด (รายการสูตร / รายการบันทึก / ตัวเลขกระดิ่ง)
Map<String, Object> homeRoutes(List<Map<String, dynamic>> recipes) => {
      'GET /recipes': paged(recipes),
      'GET /favorites': paged([]),
      'GET /notifications/unread-count': {
        'data': {'count': 0},
      },
    };

/// ทำให้จอเสมือนสูงขึ้น ฟอร์มยาว ๆ จะได้อยู่ในจอทั้งหมด (คืนค่าเดิมหลังจบเทส)
Future<void> useTallScreen(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(800, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

/// เลื่อนให้เห็นแล้วกด
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
}

/// หาช่องกรอกจากข้อความ hint เช่น field('เช่น 10')
Finder field(String hint) => find.widgetWithText(TextField, hint);

/// ตั้งให้มีผู้ใช้ที่ login อยู่ (ข้ามหน้า Login ไปเลย)
void loginAs({String displayName = 'Chanan', String role = 'user'}) {
  Session.current.value = AppUser.fromJson(userJson(displayName: displayName, role: role));
  ApiClient.token = 'fake-token';
}
