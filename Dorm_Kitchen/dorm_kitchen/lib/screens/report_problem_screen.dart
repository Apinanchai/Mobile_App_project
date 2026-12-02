import 'package:flutter/material.dart';
import 'report_store.dart';
import '../services/api.dart';

/// หน้าแจ้งปัญหาถึง Admin (ฝั่งผู้ใช้)
/// - เปิดจากโปรไฟล์: เลือกหมวดเองได้
/// - เปิดจากสูตร/คอมเมนต์: ส่ง [initialCategory] และ [subject] มาให้ล่วงหน้า
class ReportProblemScreen extends StatefulWidget {
  final String initialCategory;

  /// ข้อความที่แสดงบนหน้าจอให้ผู้ใช้เห็นว่ากำลังรายงานอะไร (ไม่ได้ส่งไป backend)
  final String subject;

  /// ผูกเรื่องที่แจ้งกับสูตร / ความคิดเห็น / ผู้ใช้ (ให้ Admin กดดูได้)
  final int? recipeId;
  final int? commentId;
  final int? reportedUserId;

  const ReportProblemScreen({
    super.key,
    this.initialCategory = 'bug',
    this.subject = '',
    this.recipeId,
    this.commentId,
    this.reportedUserId,
  });

  @override
  State<ReportProblemScreen> createState() => _ReportProblemScreenState();
}

class _ReportProblemScreenState extends State<ReportProblemScreen> {
  static const Color primary = Color(0xFFC65A2B);
  static const Color background = Color(0xFFFAF6F0);
  static const Color textColor = Color(0xFF302B27);
  static const Color secondary = Color(0xFF81776D);
  static const Color border = Color(0xFFE5DDD3);
  static const Color tint = Color(0xFFFBE9DD);

  late String _category = widget.initialCategory;

  /// ตัวเลือกหมวดแยกตามที่มาของการรายงาน
  /// - รายงานความคิดเห็น: ความคิดเห็นไม่เหมาะสม / ผู้ใช้มีพฤติกรรมไม่เหมาะสม / อื่น ๆ
  /// - รายงานสูตร: สูตรอาหารไม่เหมาะสม / อื่น ๆ
  /// - แจ้งปัญหาจากหน้าโปรไฟล์: แอปมีปัญหา / อื่น ๆ
  List<ReportCategory> get _options {
    final keys = switch (widget.initialCategory) {
      'comment' => ['comment', 'user', 'other'],
      'recipe' => ['recipe', 'other'],
      _ => ['bug', 'other'],
    };
    return [
      for (final k in keys) ReportStore.categories.firstWhere((c) => c.key == k),
    ];
  }

  String get _title => switch (widget.initialCategory) {
    'comment' => 'รายงานความคิดเห็น',
    'recipe' => 'รายงานสูตรอาหาร',
    _ => 'แจ้งปัญหาการใช้งานแอป',
  };
  final _detail = TextEditingController();
  String? _error;
  bool _sending = false;
  bool _loadingMine = true;

  @override
  void initState() {
    super.initState();
    _loadMine();
  }

  Future<void> _loadMine() async {
    try {
      await ReportStore.loadMine();
    } catch (_) {
      // แสดงรายการว่างไปก่อน
    }
    if (mounted) setState(() => _loadingMine = false);
  }

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_detail.text.trim().length < 5) {
      setState(() => _error = 'กรุณาอธิบายปัญหาอย่างน้อย 5 ตัวอักษร');
      return;
    }
    setState(() => _sending = true);
    try {
      await ReportStore.submit(
        category: _category,
        detail: _detail.text,
        recipeId: widget.recipeId,
        commentId: widget.commentId,
        // รายงานผู้ใช้: ผูกกับเจ้าของคอมเมนต์ที่กดรายงาน
        reportedUserId: _category == 'user' ? widget.reportedUserId : null,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e is ApiException ? e.firstDetail : 'ส่งไม่สำเร็จ กรุณาลองใหม่';
      });
      return;
    }
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = false;
      _detail.clear();
      _error = null;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('ส่งเรื่องถึง Admin แล้ว ขอบคุณที่แจ้งครับ')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final mine = ReportStore.mine;

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        title: Text(
          _title,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.subject.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.flag_outlined, size: 18, color: primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'เรื่องที่แจ้ง: ${widget.subject}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            _label('หมวดของปัญหา'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in _options)
                  ChoiceChip(
                    label: Text(c.label),
                    selected: _category == c.key,
                    onSelected: (_) => setState(() => _category = c.key),
                    selectedColor: tint,
                    backgroundColor: Colors.white,
                    showCheckmark: false,
                    side: BorderSide(
                      color: _category == c.key ? primary : border,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _category == c.key ? primary : textColor,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            _label('รายละเอียด'),
            const SizedBox(height: 8),
            TextField(
              controller: _detail,
              maxLines: 5,
              maxLength: 500,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                hintText: 'อธิบายสิ่งที่เกิดขึ้น เพื่อให้ Admin ตรวจสอบได้ง่ายขึ้น',
                hintStyle: const TextStyle(color: secondary, fontSize: 13),
                errorText: _error,
                filled: true,
                fillColor: Colors.white,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: primary, width: 1.5),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Colors.red),
                ),
                focusedErrorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Colors.red, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _sending ? null : _submit,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send, size: 18),
                label: const Text(
                  'ส่งถึง Admin',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            _label('เรื่องที่ฉันแจ้งไว้ (${mine.length})'),
            const SizedBox(height: 10),
            if (_loadingMine)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator(color: primary)),
              )
            else if (mine.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    'ยังไม่เคยแจ้งปัญหา',
                    style: TextStyle(fontSize: 13, color: secondary),
                  ),
                ),
              )
            else
              for (final r in mine) _myReportTile(r),
          ],
        ),
      ),
    );
  }

  Widget _label(String t) => Text(
        t,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      );

  Widget _myReportTile(ReportItem r) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  ReportStore.labelOf(r.category) +
                      (r.subject.isNotEmpty ? ' · ${r.subject}' : ''),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: r.resolved ? const Color(0xFFE3F1E4) : tint,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  r.resolved ? 'จัดการแล้ว' : 'รอ Admin ตรวจสอบ',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: r.resolved ? const Color(0xFF2E7D32) : primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            r.detail,
            style: const TextStyle(fontSize: 12, color: textColor, height: 1.4),
          ),
          const SizedBox(height: 4),
          Text(r.date, style: const TextStyle(fontSize: 11, color: secondary)),
          if (r.adminReply.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF0EAE1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Admin: ${r.adminReply}',
                style: const TextStyle(
                  fontSize: 12,
                  color: textColor,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
