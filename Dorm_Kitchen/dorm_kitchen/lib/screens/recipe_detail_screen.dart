import 'dart:typed_data';
import 'app_bottom_nav.dart';
import 'edit_recipe_screen.dart';
import 'favorite_store.dart';
import 'recipe_content.dart';
import 'report_problem_screen.dart';
import 'user_avatar.dart';
import 'package:flutter/material.dart';
import '../services/api.dart';

class RecipeDetailScreen extends StatefulWidget {
  final Map<String, dynamic>? recipe;

  const RecipeDetailScreen({super.key, this.recipe});

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  static const Color primary = Color(0xFFC65A2B);
  static const Color background = Color(0xFFFAF6F0);
  static const Color textColor = Color(0xFF302B27);
  static const Color secondary = Color(0xFF81776D);
  static const Color border = Color(0xFFE5DDD3);
  static const Color beige = Color(0xFFF0EAE1);

  /// ข้อมูลสูตร: เริ่มจากที่หน้าก่อนส่งมา แล้วโหลดฉบับเต็ม (วัตถุดิบ/ขั้นตอน) จาก API
  late Map<String, dynamic>? _recipe =
      widget.recipe == null ? null : Map<String, dynamic>.from(widget.recipe!);
  bool _loading = false;
  bool _busy = false;
  String? _loadError;

  int? get _id => RecipeMapper.idOf(_recipe);

  /// เป็นเจ้าของสูตรไหม (backend ส่ง isOwner มาให้) — คนอื่นแก้/ลบไม่ได้
  bool get _isOwner => RecipeMapper.isTrue(_recipe, 'isOwner');

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// GET /api/recipes/:id
  Future<void> _load() async {
    final id = _id;
    if (id == null) return;
    setState(() => _loading = true);
    try {
      final fresh = await RecipeApi.get(id);
      if (!mounted) return;
      setState(() {
        _recipe = fresh;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e is ApiException ? e.message : 'โหลดสูตรไม่สำเร็จ');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
  }

  String get recipeName =>
      (_recipe?['name'] ?? 'ข้าวไข่ข้นเบคอนสด').toString();

  String get cookingTime => (_recipe?['time'] ?? '10 นาที').toString();

  String get price => (_recipe?['price'] ?? '฿35').toString();

  // สูตรจาก backend (มี id) หรือสูตรที่มีวัตถุดิบ/ขั้นตอนจริง — ไม่ใช่เมนูตัวอย่าง
  bool get _hasCustom =>
      _recipe?['id'] != null || RecipeContent.hasCustom(_recipe);

  static const String _sampleDescription =
      'ไข่นุ่ม ๆ ราดข้าวอุ่น ๆ มีซอสเบา ๆ ไม่ต้องติดเตา เหมาะกับวันเรียนแน่น';

  String get _description => _hasCustom
      ? (_recipe?['description'] ?? '').toString()
      : _sampleDescription;

  String get _servings => (_recipe?['servings'] ?? '1').toString();

  List<List<String>> get _ingredientRows => RecipeContent.ingredients(
    _recipe,
  ).map((e) => [e['name'] ?? '', e['amount'] ?? '']).toList();

  List<List<String>> get _stepRows => RecipeContent.steps(
    _recipe,
  ).map((e) => [e['title'] ?? '', e['description'] ?? '']).toList();

  String get _equipmentText {
    if (!_hasCustom) return 'ไมโครเวฟ (600 วัตต์) · ชามทนความร้อน · ส้อม';
    final list = RecipeContent.equipmentList(_recipe);
    return list.isEmpty ? 'ไม่ได้ระบุอุปกรณ์' : list.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(19, 12, 19, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    if (_loading) ...[
                      const SizedBox(height: 8),
                      const LinearProgressIndicator(color: primary, minHeight: 2),
                    ],
                    if (_loadError != null) ...[
                      const SizedBox(height: 8),
                      Text(_loadError!, style: const TextStyle(fontSize: 11, color: Colors.red)),
                    ],
                    const SizedBox(height: 17),
                    if (_isOwner) ...[
                      _buildInfoBox(),
                      const SizedBox(height: 14),
                    ],
                    _buildFoodImage(),
                    const SizedBox(height: 14),
                    _buildTags(),
                    const SizedBox(height: 18),
                    _buildRecipeTitle(),
                    const SizedBox(height: 16),
                    _buildRecipeInfo(),
                    const SizedBox(height: 14),
                    _buildAuthor(),
                    const Divider(color: border, height: 28),
                    _buildSectionTitle('วัตถุดิบ', trailing: 'สำหรับ $_servings ที่'),
                    const SizedBox(height: 10),
                    _buildIngredients(),
                    const SizedBox(height: 17),
                    _buildEquipment(),
                    const SizedBox(height: 18),
                    _buildSteps(),
                    const SizedBox(height: 14),
                    if (!_hasCustom) _buildWarning(),
                    const SizedBox(height: 14),
                    if (_isOwner) _buildActionButtons(),
                  ],
                ),
              ),
            ),
            _buildBottomNavigation(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            _isOwner ? 'สูตรของฉัน' : 'สูตรอาหาร',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ),
        // รายงานได้เฉพาะสูตรของคนอื่น (backend ไม่รับรายงานสูตรตัวเอง)
        if (!_isOwner)
          IconButton(
            tooltip: 'รายงานสูตรนี้ถึง Admin',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ReportProblemScreen(
                  initialCategory: 'recipe',
                  subject: recipeName,
                  recipeId: _id,
                ),
              ),
            ),
            icon: const Icon(Icons.flag_outlined, size: 22, color: secondary),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
      ],
    );
  }

  Widget _buildInfoBox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFBE9DD),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: primary, size: 17),
          SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'คุณเป็นเจ้าของสูตรนี้',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'แก้ไขหรือลบสูตรของคุณได้ ผู้ใช้คนอื่นเห็นเฉพาะเมนูปกติ',
                  style: TextStyle(fontSize: 10, color: textColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFoodImage() {
    if (RecipeContent.hasImage(_recipe)) {
      return Container(
        height: 200,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: beige,
          borderRadius: BorderRadius.circular(13),
        ),
        child: RecipeContent.image(_recipe),
      );
    }
    return Container(
      height: 148,
      width: double.infinity,
      decoration: BoxDecoration(
        color: beige,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Center(
        child: SizedBox(
          width: 185,
          height: 112,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 180,
                height: 108,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFEFA),
                  borderRadius: BorderRadius.circular(100),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x22000000),
                      blurRadius: 3,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
              ),
              Container(
                width: 145,
                height: 82,
                decoration: BoxDecoration(
                  color: const Color(0xFFF5E8C9),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              Container(
                width: 112,
                height: 59,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFCF3),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              Positioned(
                left: 45,
                top: 34,
                child: Container(
                  width: 33,
                  height: 33,
                  decoration: const BoxDecoration(
                    color: Color(0xFFECAF45),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Positioned(
                right: 43,
                top: 40,
                child: Transform.rotate(
                  angle: 0.25,
                  child: Container(
                    width: 37,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD6AD7C),
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
              ),
              const Positioned(
                right: 66,
                top: 22,
                child: Icon(Icons.eco, color: Color(0xFF6F8C62), size: 22),
              ),
              const Positioned(
                right: 53,
                top: 38,
                child: Icon(Icons.eco, color: Color(0xFF6F8C62), size: 19),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTags() {
    final tags = _hasCustom
        ? <String>[
            ...RecipeContent.equipmentList(_recipe),
            if ((_recipe?['category'] ?? '').toString().isNotEmpty)
              _recipe!['category'].toString(),
          ]
        : ['ไมโครเวฟ', 'จานข้าว', 'ทำง่าย'];

    return Wrap(
      spacing: 7,
      children: tags.map((tag) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: beige,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            tag,
            style: const TextStyle(fontSize: 9, color: secondary),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRecipeTitle() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          recipeName,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        if (_description.isNotEmpty) ...[
          const SizedBox(height: 7),
          Text(
            _description,
            style: const TextStyle(fontSize: 11, height: 1.6, color: secondary),
          ),
        ],
      ],
    );
  }

  Widget _buildRecipeInfo() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
      decoration: BoxDecoration(
        color: beige,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _infoItem('เวลา', cookingTime),
          _infoItem('งบต่อที่', price),
          _infoItem('สำหรับ', '$_servings คน'),
        ],
      ),
    );
  }

  Widget _infoItem(String title, String value) {
    return Column(
      children: [
        Text(title, style: const TextStyle(fontSize: 9, color: secondary)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
      ],
    );
  }

  Widget _buildAuthor() {
    final author = (_recipe?['author'] ?? '').toString();
    final avatarUrl = (_recipe?['authorAvatarUrl'] ?? '').toString();
    return Row(
      children: [
        UserAvatar(
          size: 28,
          fontSize: 11,
          url: avatarUrl.isEmpty ? null : avatarUrl,
          letter: author.isNotEmpty ? author[0] : '?',
        ),
        const SizedBox(width: 9),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isOwner ? '$author • คุณ' : author,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'เพิ่มสูตรเมื่อวันที่ ${_recipe?['addedDate'] ?? '30 ต.ค. 2569'}',
              style: const TextStyle(fontSize: 9, color: secondary),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title, {String? trailing}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        if (trailing != null)
          Text(trailing, style: const TextStyle(fontSize: 9, color: secondary)),
      ],
    );
  }

  Widget _buildIngredients() {
    final defaultIngredients = [
      ['ข้าวสวย', '1 ถ้วย'],
      ['ไข่ไก่', '2 ฟอง'],
      ['เบคอน', '2 ช้อนโต๊ะ'],
      ['ซีอิ๊วขาว', '1 ช้อนชา'],
      ['ต้นหอมซอย', '1 ช้อนโต๊ะ'],
    ];
    final ingredients = _hasCustom ? _ingredientRows : defaultIngredients;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        children: ingredients.map((item) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  item[0],
                  style: const TextStyle(fontSize: 10, color: textColor),
                ),
                Text(
                  item[1],
                  style: const TextStyle(fontSize: 10, color: secondary),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildEquipment() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('อุปกรณ์ที่ใช้'),
        const SizedBox(height: 8),
        Text(
          _equipmentText,
          style: TextStyle(fontSize: 10, color: textColor),
        ),
      ],
    );
  }

  Widget _buildSteps() {
    final defaultSteps = [
      [
        'ผสมไข่ให้เข้ากัน',
        'ตอกไข่ไก่ลงในถ้วยที่ใช้ไมโครเวฟได้ เติมนมและซีอิ๊วขาว ตีด้วยส้อมให้เข้ากัน',
      ],
      [
        'เข้าไมโครเวฟทีละช่วง',
        'ใช้ไฟ 600 วัตต์ 45 วินาที นำออกมาคน แล้วนำต่ออีกครั้งละ 20 วินาทีจนไข่สุก',
      ],
      [
        'จัดจานพร้อมเสิร์ฟ',
        'อุ่นข้าวสวย 1 ถ้วย ตักไข่ราดบนข้าว โรยต้นหอม พักให้คลายร้อนก่อนรับประทาน',
      ],
    ];
    final steps = _hasCustom ? _stepRows : defaultSteps;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('ลงมือทำกัน'),
        const SizedBox(height: 10),
        ...List.generate(steps.length, (index) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 21,
                  height: 21,
                  decoration: BoxDecoration(
                    color: beige,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Center(
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        color: primary,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        steps[index][0],
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        steps[index][1],
                        style: const TextStyle(
                          fontSize: 10,
                          height: 1.5,
                          color: secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildWarning() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFFFBE9DD),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: primary, size: 17),
          SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'กินเล็ก ๆ จากครัวเด็กหอ',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'ไข่ไก่ต้องสุกทั่วถึงในไมโครเวฟ ใช้ชามที่เข้าไมโครเวฟได้ และใช้ผ้ากันร้อนจับภาชนะ',
                  style: TextStyle(fontSize: 9, height: 1.5, color: textColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 42,
          child: ElevatedButton.icon(
            onPressed: _busy ? null : _openEdit,
            icon: const Icon(Icons.edit, size: 16, color: Colors.white),
            label: const Text(
              'แก้ไขสูตรอาหาร',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: primary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 42,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _confirmDelete,
            icon: const Icon(Icons.delete_outline, size: 16, color: textColor),
            label: const Text(
              'ลบสูตรของฉัน',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              side: const BorderSide(color: border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // เปิดหน้าแก้ไขสูตร แล้วส่งค่าที่แก้ไปที่ backend (PUT /api/recipes/:id)
  Future<void> _openEdit() async {
    final recipe = _recipe;
    final id = _id;
    if (recipe == null || id == null || _busy) return;

    // เตรียมข้อมูลปัจจุบัน (วัตถุดิบ/ขั้นตอน/อุปกรณ์) ให้หน้าแก้ไขแสดงของเดิม
    final editData = Map<String, dynamic>.from(recipe);
    editData['description'] = _description;
    editData['image'] = RecipeContent.imageBytes(recipe);
    editData['imageUrl'] = RecipeContent.imageUrl(recipe);
    editData['ingredients'] = RecipeContent.ingredients(recipe);
    editData['steps'] = RecipeContent.steps(recipe);
    editData['equipmentList'] = RecipeContent.equipmentList(recipe);

    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (context) => EditRecipeScreen(recipeData: editData),
      ),
    );
    if (result == null || !mounted) return;

    List<Map<String, String>> rows(dynamic v) => [
          for (final e in (v as List? ?? const []))
            {for (final en in (e as Map).entries) '${en.key}': '${en.value}'},
        ];

    final payload = RecipeMapper.toPayload(
      name: '${result['name'] ?? recipeName}',
      description: '${result['description'] ?? ''}',
      time: '${result['time'] ?? cookingTime}',
      price: '${result['price'] ?? price}',
      servings: '${result['servings'] ?? _servings}',
      category: '${result['category'] ?? recipe['category']}',
      equipment: [
        for (final e in (result['equipmentList'] as List? ?? const [])) '$e',
      ],
      ingredients: rows(result['ingredients']),
      steps: rows(result['steps']),
    );

    setState(() => _busy = true);
    try {
      await RecipeApi.update(id, payload);
      // รูปอาหาร (เปลี่ยนหรือลบเฉพาะเมื่อผู้ใช้แก้ไขรูปจริง ๆ)
      if (result['imageChanged'] == true) {
        final img = result['image'];
        if (img is Uint8List) {
          await RecipeApi.uploadImage(id, img);
        } else {
          await RecipeApi.removeImage(id);
        }
      }
      await _load();
      final fresh = _recipe;
      if (fresh != null && FavoriteStore.isSaved(fresh)) {
        FavoriteStore.updateIfSaved(fresh);
      }
      _snack('บันทึกการแก้ไขแล้ว');
    } catch (e) {
      _snack(e is ApiException ? e.firstDetail : 'บันทึกไม่สำเร็จ กรุณาลองใหม่');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _confirmDelete() {
    // เก็บ messenger/navigator ไว้ก่อน เพื่อแจ้งเตือนหลังกลับไปหน้าก่อนหน้า
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final deletedName = (_recipe?['name'] ?? 'เมนูนี้').toString();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: background,
        title: const Text('ลบสูตรอาหาร'),
        content: const Text('คุณต้องการลบสูตรอาหารนี้ใช่หรือไม่?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('ยกเลิก', style: TextStyle(color: secondary)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              final id = _id;
              if (id == null) return;
              setState(() => _busy = true);
              try {
                // DELETE /api/recipes/:id (รายการโปรด/ถูกใจ/ความคิดเห็นของสูตรนี้หายตามไปด้วย)
                await RecipeApi.delete(id);
              } catch (e) {
                if (mounted) setState(() => _busy = false);
                _snack(e is ApiException ? e.message : 'ลบไม่สำเร็จ กรุณาลองใหม่');
                return;
              }
              FavoriteStore.forget(_recipe!);
              // กลับออกไปหน้าก่อนหน้า (หน้าโปรไฟล์หรือหน้าหลัก)
              navigator.pop();
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    duration: const Duration(seconds: 1),
                    content: Text(
                      'เมนู "$deletedName" ถูกลบแล้ว เพราะคุณกดลบสูตรนี้ '
                      'จึงหายจากโปรไฟล์และรายการบันทึก',
                    ),
                  ),
                );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(
                0xFFD9534F,
              ), // ใช้โทนสีแดง/ส้มเข้มเพื่อให้สื่อถึงการลบและตัดกับพื้นหลังชัดเจน
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('ลบสูตร', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavigation() {
    // ใช้แถบเมนูกลางของแอป เพื่อให้กดไปหน้าหลัก/บันทึก/เพิ่มสูตร/โปรไฟล์ได้จริง
    return const AppBottomNav(currentIndex: -1);
  }
}
