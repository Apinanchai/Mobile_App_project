import 'package:flutter/material.dart';
import 'admin_pages.dart';
import 'report_store.dart';
import '../services/api.dart';
import 'admin_dashboard_screen.dart';
import 'admin_reported_comment_screen.dart';

const Color _primary = Color(0xFFC65A2B);
const Color _background = Color(0xFFFAF6F0);
const Color _textColor = Color(0xFF302B27);
const Color _secondary = Color(0xFF81776D);
const Color _border = Color(0xFFE5DDD3);
const Color _beige = Color(0xFFF0EAE1);
const Color _tint = Color(0xFFFBE9DD);
const Color _green = Color(0xFF2E7D32);
const Color _greenBg = Color(0xFFE3F1E4);

/// ชื่อประเภทของสิ่งที่ถูกรายงาน (สูตรอาหาร / ความคิดเห็น / ผู้ใช้ / ปัญหาของแอป)
String _targetLabel(ReportItem r) => switch (r.targetType) {
  'recipe' => 'สูตรอาหาร',
  'comment' => 'ความคิดเห็น',
  'user' => 'ผู้ใช้',
  _ => 'ปัญหาการใช้งานแอป',
};

IconData _iconOf(String category) {
  switch (category) {
    case 'recipe':
      return Icons.menu_book_outlined;
    case 'comment':
      return Icons.chat_bubble_outline;
    case 'user':
      return Icons.person_off_outlined;
    case 'bug':
      return Icons.bug_report_outlined;
    default:
      return Icons.help_outline;
  }
}

Widget _statusBadge(bool resolved) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
  decoration: BoxDecoration(
    color: resolved ? _greenBg : _tint,
    borderRadius: BorderRadius.circular(6),
  ),
  child: Text(
    resolved ? 'จัดการแล้ว' : 'รอดำเนินการ',
    style: TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.bold,
      color: resolved ? _green : _primary,
    ),
  ),
);

// ───────────────────── รายการเรื่องที่ผู้ใช้แจ้ง (Admin) ─────────────────────

class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  int _filter = 0; // 0 = รอดำเนินการ, 1 = จัดการแล้ว, 2 = ทั้งหมด
  String _categoryFilter = 'all'; // 'all' หรือ key ตาม ReportStore.categories
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _openCategoryFilterSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'กรองตามหมวดการแจ้งปัญหา',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: _textColor,
                          ),
                        ),
                        const Spacer(),
                        if (_categoryFilter != 'all')
                          TextButton(
                            onPressed: () {
                              setState(() => _categoryFilter = 'all');
                              Navigator.pop(sheetContext);
                            },
                            child: const Text(
                              'ล้างตัวกรอง',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: _primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.apps,
                        color: _categoryFilter == 'all' ? _primary : _secondary,
                      ),
                      title: const Text(
                        'ทุกหมวด',
                        style: TextStyle(fontSize: 14, color: _textColor),
                      ),
                      trailing: _categoryFilter == 'all'
                          ? const Icon(Icons.check, color: _primary)
                          : null,
                      onTap: () {
                        setState(() => _categoryFilter = 'all');
                        Navigator.pop(sheetContext);
                      },
                    ),
                    for (final c in ReportStore.categories)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          _iconOf(c.key),
                          color: _categoryFilter == c.key
                              ? _primary
                              : _secondary,
                        ),
                        title: Text(
                          c.label,
                          style: const TextStyle(
                            fontSize: 14,
                            color: _textColor,
                          ),
                        ),
                        trailing: _categoryFilter == c.key
                            ? const Icon(Icons.check, color: _primary)
                            : null,
                        onTap: () {
                          setState(() => _categoryFilter = c.key);
                          Navigator.pop(sheetContext);
                        },
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// GET /api/admin/reports
  Future<void> _load() async {
    try {
      await ReportStore.loadAll();
      ReportStore.markReportsAsSeen(); // เข้าหน้า report แล้วให้จุด/ตัวเลขหายไป
      _error = null;
    } catch (e) {
      _error = e is ApiException ? e.message : 'โหลดรายการไม่สำเร็จ';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _open(ReportItem r) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AdminReportDetailScreen(report: r)),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final all = ReportStore.reports;
    final items = all.where((r) {
      final statusOk = _filter == 0
          ? !r.resolved
          : _filter == 1
          ? r.resolved
          : true;
      final categoryOk =
          _categoryFilter == 'all' || r.category == _categoryFilter;
      return statusOk && categoryOk;
    }).toList();

    final labels = [
      'รอดำเนินการ (${ReportStore.openCount})',
      'จัดการแล้ว (${ReportStore.totalCount - ReportStore.openCount})',
      'ทั้งหมด (${ReportStore.totalCount})',
    ];

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        title: const Text(
          'เรื่องที่ผู้ใช้แจ้ง',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      bottomNavigationBar: _buildBottomNavigation(context, 2),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: labels.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => ChoiceChip(
                        label: Text(labels[i]),
                        selected: _filter == i,
                        onSelected: (_) => setState(() => _filter = i),
                        showCheckmark: false,
                        selectedColor: _tint,
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: _filter == i ? _primary : _border,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _filter == i ? _primary : _textColor,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: _categoryFilter != 'all' ? _tint : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _openCategoryFilterSheet,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _categoryFilter != 'all' ? _primary : _border,
                        ),
                      ),
                      child: Icon(
                        _categoryFilter != 'all'
                            ? _iconOf(_categoryFilter)
                            : Icons.filter_list,
                        size: 19,
                        color: _categoryFilter != 'all' ? _primary : _textColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: _primary),
                  )
                : _error != null
                ? Center(
                    child: Text(
                      _error!,
                      style: const TextStyle(fontSize: 13, color: _secondary),
                    ),
                  )
                : items.isEmpty
                ? Center(
                    child: Text(
                      _filter == 0
                          ? 'ไม่มีเรื่องที่รอดำเนินการ'
                          : 'ไม่พบรายการ',
                      style: const TextStyle(fontSize: 13, color: _secondary),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => _tile(items[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _tile(ReportItem r) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _open(r),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _beige,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_iconOf(r.category), color: _primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // รายงานอะไร · เรื่องอะไร
                    Text(
                      '${_targetLabel(r)} · ${ReportStore.labelOf(r.category)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: _textColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      r.detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: _textColor),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      // ใครรายงาน · ของใคร
                      'รายงานโดย ${r.reporterName}'
                      '${r.targetOwnerName != null ? ' · ของ ${r.targetOwnerName}' : ''}'
                      ' · ${r.date}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: _secondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _statusBadge(r.resolved),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavigation(BuildContext context, int currentIndex) {
    final List<Map<String, dynamic>> items = [
      {'icon': Icons.home_outlined, 'activeIcon': Icons.home, 'label': 'Home'},
      {
        'icon': Icons.menu_book_outlined,
        'activeIcon': Icons.menu_book,
        'label': 'จัดการสูตร',
      },
      {
        'icon': Icons.flag_outlined,
        'activeIcon': Icons.flag,
        'label': 'เรื่องที่แจ้ง',
      },
    ];

    return Container(
      height: 60,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: List.generate(items.length, (index) {
            final isActive = currentIndex == index;
            return Expanded(
              child: InkWell(
                onTap: () {
                  if (currentIndex == index) return;

                  if (index == 0) {
                    Navigator.pushReplacement(
                      context,
                      PageRouteBuilder(
                        pageBuilder: (_, _, _) => const AdminDashboardScreen(),
                        transitionDuration: Duration.zero,
                        reverseTransitionDuration: Duration.zero,
                      ),
                    );
                  } else if (index == 1) {
                    Navigator.pushReplacement(
                      context,
                      PageRouteBuilder(
                        pageBuilder: (_, _, _) =>
                            const AdminManageRecipesScreen(),
                        transitionDuration: Duration.zero,
                        reverseTransitionDuration: Duration.zero,
                      ),
                    );
                  } else if (index == 2) {
                    Navigator.pushReplacement(
                      context,
                      PageRouteBuilder(
                        pageBuilder: (_, _, _) => const AdminReportsScreen(),
                        transitionDuration: Duration.zero,
                        reverseTransitionDuration: Duration.zero,
                      ),
                    );
                  }
                },
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      (isActive
                              ? items[index]['activeIcon']
                              : items[index]['icon'])
                          as IconData,
                      size: 23,
                      color: isActive ? _primary : _secondary,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      items[index]['label'] as String,
                      style: TextStyle(
                        fontSize: 10,
                        color: isActive ? _primary : _secondary,
                        fontWeight: isActive
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

// ───────────────────── รายละเอียดเรื่องที่แจ้ง (Admin) ─────────────────────

class AdminReportDetailScreen extends StatefulWidget {
  final ReportItem report;

  const AdminReportDetailScreen({super.key, required this.report});

  @override
  State<AdminReportDetailScreen> createState() =>
      _AdminReportDetailScreenState();
}

class _AdminReportDetailScreenState extends State<AdminReportDetailScreen> {
  late final TextEditingController _reply = TextEditingController(
    text: widget.report.adminReply,
  );

  ReportItem get r => widget.report;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  bool _saving = false;

  /// ลบความคิดเห็นที่ถูกรายงานไปแล้วจากหน้านี้
  bool _commentDeleted = false;

  /// เปิดดูความคิดเห็นที่ถูกรายงาน (มีปุ่มลบพร้อมเหตุผลในหน้านั้น)
  Future<void> _openReportedComment() async {
    final deleted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => AdminReportedCommentScreen(report: r)),
    );
    if (deleted == true && mounted) setState(() => _commentDeleted = true);
  }

  // สูตรที่ถูกรายงาน (ถ้ายังอยู่ในระบบ) — backend ส่ง recipe.id มาให้
  Map<String, String>? get _reportedRecipe {
    final id = r.recipeId;
    if (id == null) return null;
    return {'id': '$id', 'name': r.recipeTitle ?? r.subject};
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  /// PATCH /api/admin/reports/:id — กด "จัดการแล้ว" แล้วย้อนกลับไม่ได้
  /// (backend ตอบ 409 REPORT_RESOLVED ถ้าพยายามแก้เรื่องที่ปิดแล้ว)
  Future<void> _resolve() async {
    setState(() => _saving = true);
    try {
      await ReportStore.update(
        r,
        adminReply: _reply.text.trim(),
        resolve: true,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack(e is ApiException ? e.message : 'บันทึกไม่สำเร็จ');
      return;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    _snack('ทำเครื่องหมายว่าจัดการแล้ว และแจ้งเตือนผู้แจ้งแล้ว');
  }

  Future<void> _deleteReport() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: _background,
        title: const Text('ลบรายการแจ้งปัญหา'),
        content: const Text('ต้องการลบรายการนี้ออกจากระบบใช่หรือไม่?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('ยกเลิก', style: TextStyle(color: _secondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text(
              'ลบ',
              style: TextStyle(color: _primary, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ReportStore.delete(r); // DELETE /api/admin/reports/:id
    } catch (e) {
      if (mounted) _snack(e is ApiException ? e.message : 'ลบไม่สำเร็จ');
      return;
    }
    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final recipe = _reportedRecipe;

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        title: const Text(
          'รายละเอียดเรื่องที่แจ้ง',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'ลบรายการ',
            onPressed: _deleteReport,
            icon: const Icon(Icons.delete_outline, color: _primary),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_iconOf(r.targetType == 'app' ? r.category : r.targetType), color: _primary, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'รายงาน${_targetLabel(r)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _textColor,
                    ),
                  ),
                ),
                _statusBadge(r.resolved),
              ],
            ),
            const SizedBox(height: 14),
            // แยก 4 ส่วน: ใครรายงาน / รายงานอะไร / ของใคร / เรื่องอะไร
            _box(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _field(
                    Icons.person_outline,
                    'ผู้รายงาน',
                    '${r.reporterName}${r.reporterEmail.isNotEmpty ? ' (${r.reporterEmail})' : ''}\n${r.date}',
                  ),
                  const Divider(height: 22, color: _border),
                  _field(
                    Icons.flag_outlined,
                    'รายงานอะไร',
                    _targetLabel(r) +
                        (r.targetSnapshot.isNotEmpty ? '\n"${r.targetSnapshot}"' : '') +
                        (r.targetDeleted ? '\n(ถูกลบออกจากระบบแล้ว)' : ''),
                  ),
                  if (r.targetType != 'app') ...[
                    const Divider(height: 22, color: _border),
                    _field(
                      Icons.badge_outlined,
                      r.targetType == 'user' ? 'ผู้ใช้ที่ถูกรายงาน' : 'เจ้าของ',
                      r.targetOwnerName ?? '- (บัญชีถูกลบแล้ว)',
                    ),
                  ],
                  const Divider(height: 22, color: _border),
                  _field(
                    Icons.report_gmailerrorred_outlined,
                    'เหตุผลที่รายงาน',
                    ReportStore.labelOf(r.category),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    r.detail,
                    style: const TextStyle(
                      fontSize: 14,
                      color: _textColor,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            if (recipe != null) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AdminRecipeReviewScreen(recipe: recipe),
                      ),
                    );
                    if (mounted) setState(() {});
                  },
                  icon: const Icon(Icons.menu_book_outlined, size: 18),
                  label: const Text(
                    'ตรวจสอบ / ลบสูตรที่ถูกรายงาน',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _primary,
                    side: const BorderSide(color: _primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ] else if (r.targetType == 'recipe') ...[
              const SizedBox(height: 10),
              const Text(
                'สูตรนี้ถูกลบออกจากระบบแล้ว',
                style: TextStyle(fontSize: 12, color: _secondary),
              ),
            ],

            // ความคิดเห็นที่ถูกรายงาน (หมวดความคิดเห็น หรือรายงานผู้ใช้จากคอมเมนต์)
            if (r.commentId != null && !_commentDeleted) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: _openReportedComment,
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                  label: const Text(
                    'ดู / ลบความคิดเห็นที่ถูกรายงาน',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _primary,
                    side: const BorderSide(color: _primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              if (r.commentRecipeTitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  'อยู่ในสูตร "${r.commentRecipeTitle}" · เขียนโดย ${r.commentAuthorName ?? '-'}',
                  style: const TextStyle(fontSize: 12, color: _secondary),
                ),
              ],
            ] else if (r.targetType == 'comment' || _commentDeleted) ...[
              const SizedBox(height: 10),
              const Text(
                'ความคิดเห็นนี้ถูกลบออกจากระบบแล้ว',
                style: TextStyle(fontSize: 12, color: _secondary),
              ),
            ],
            const SizedBox(height: 20),
            const Text(
              'ข้อความตอบกลับผู้แจ้ง (ไม่บังคับ)',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: _textColor,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _reply,
              readOnly: r.resolved,
              maxLines: 3,
              maxLength: 300,
              decoration: InputDecoration(
                hintText: 'เช่น ตรวจสอบแล้ว และลบสูตรดังกล่าวออกจากระบบ',
                hintStyle: const TextStyle(color: _secondary, fontSize: 13),
                filled: true,
                fillColor: Colors.white,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _primary, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                // จัดการแล้ว = ปิดเรื่อง กดย้อนกลับไม่ได้
                onPressed: (r.resolved || _saving) ? null : _resolve,
                icon: Icon(
                  r.resolved ? Icons.check_circle : Icons.check_circle_outline,
                  size: 20,
                ),
                label: Text(
                  r.resolved ? 'จัดการแล้ว' : 'ทำเครื่องหมายว่าจัดการแล้ว',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFFE3F1E4),
                  disabledForegroundColor: const Color(0xFF2E7D32),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            if (r.resolved) ...[
              const SizedBox(height: 8),
              const Text(
                'เรื่องนี้ปิดแล้ว แก้ไขข้อความหรือเปิดใหม่ไม่ได้',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: _secondary),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// หัวข้อเล็ก + ค่า ในกล่องรายละเอียดรายงาน
  Widget _field(IconData icon, String label, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 18, color: _secondary),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: _secondary)),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(fontSize: 14, color: _textColor, fontWeight: FontWeight.w600, height: 1.4),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _box(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _border),
    ),
    child: child,
  );
}
