import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'page_width.dart';
import 'app_bottom_nav.dart';
import 'recipe_image_picker.dart';
import '../services/lookups.dart';

class EditRecipeScreen extends StatefulWidget {
  final Map<String, dynamic>? recipeData;

  const EditRecipeScreen({super.key, this.recipeData});

  @override
  State<EditRecipeScreen> createState() => _EditRecipeScreenState();
}

class _EditRecipeScreenState extends State<EditRecipeScreen> {
  final Color primaryColor = const Color(0xFFC65A2B);
  final Color bgColor = const Color(0xFFFAF6F0);
  final Color textColor = const Color(0xFF302B27);
  final Color grayColor = const Color(0xFF81776D);
  final Color borderColor = const Color(0xFFE5DDD3);

  static const List<String> _knownEquipment = [
    'ไมโครเวฟ',
    'หม้อหุงข้าว',
    'หม้อไฟฟ้า',
  ];

  final _formKey = GlobalKey<FormState>();

  late TextEditingController nameController;
  late TextEditingController descController;
  late TextEditingController otherEqController;
  late TextEditingController timeController;
  late TextEditingController priceController;
  late TextEditingController servingsController;

  // รูปอาหาร: _imageChanged = true เมื่อผู้ใช้เปลี่ยน/ลบรูปในหน้านี้
  Uint8List? _imageBytes;
  bool _imageChanged = false;

  /// รูปเดิมบน server (แสดงจนกว่าผู้ใช้จะเปลี่ยน/ลบ)
  String? _imageUrl;

  bool get _hasImage => _imageBytes != null || (!_imageChanged && _imageUrl != null);

  String selectedCategory = 'จานข้าว';
  List<String> categories = ['จานข้าว', 'อาหารเส้น', 'ของว่าง', 'เครื่องดื่ม'];

  bool useMicrowave = false;
  bool useRiceCooker = false;
  bool useElectricPot = false;

  List<Map<String, TextEditingController>> ingredients = [];
  List<Map<String, TextEditingController>> steps = [];

  @override
  void initState() {
    super.initState();

    final d = widget.recipeData;
    final bool isNew = d == null; 
    final existingImage = d?['image'];
    if (existingImage is Uint8List) _imageBytes = existingImage;
    final url = d?['imageUrl'];
    if (url is String && url.isNotEmpty) _imageUrl = url;

    nameController = TextEditingController(
        text: (d?['name'] ?? (isNew ? 'ข้าวไข่ข้นนมสด' : '')).toString());
    descController = TextEditingController(
        text: (d?['description'] ??
                (isNew
                    ? 'ไข่นุ่ม ๆ ราดข้าวอุ่น ๆ อิ่มง่ายในชามเดียว ไม่ต้องมีเตา'
                    : ''))
            .toString());
    timeController = TextEditingController(
        text: d?['time']?.toString().replaceAll(RegExp(r'[^0-9]'), '') ??
            (isNew ? '10' : ''));
    priceController = TextEditingController(
        text: d?['price']?.toString().replaceAll(RegExp(r'[^0-9]'), '') ??
            (isNew ? '35' : ''));
    servingsController =
        TextEditingController(text: d?['servings']?.toString() ?? '1');

    // ---------- อุปกรณ์ ----------

    List<String> eqItems = [];
    final eqList = d?['equipmentList'];
    final eqLegacy = d?['equipment'];
    if (eqList is List) {
      eqItems = eqList.map((e) => e.toString()).toList();
    } else if (eqLegacy is List) {
      eqItems = eqLegacy.map((e) => e.toString()).toList();
    }

    if (isNew) {
      useMicrowave = true;
      otherEqController = TextEditingController(text: 'ชามทนความร้อน, ส้อม');
    } else {
      useMicrowave = eqItems.contains('ไมโครเวฟ');
      useRiceCooker = eqItems.contains('หม้อหุงข้าว');
      useElectricPot = eqItems.contains('หม้อไฟฟ้า');
      // รายการที่ไม่ใช่ 3 ตัวเลือกหลัก คืออุปกรณ์อื่น ๆ
      final others =
          eqItems.where((e) => !_knownEquipment.contains(e)).toList();
      final otherText = others.isNotEmpty
          ? others.join(', ')
          : (d['otherEquipment'] ?? '').toString();
      otherEqController = TextEditingController(text: otherText);
    }

    final cat = d?['category'];
    if (cat is String && categories.contains(cat)) {
      selectedCategory = cat;
    } else if (cat is String) {
      // ชื่อจาก backend อาจไม่ตรงกับในแอป เช่น "เส้น" = "อาหารเส้น"
      final id = Lookups.categoryId(cat);
      for (final c in categories) {
        if (id != null && Lookups.categoryId(c) == id) selectedCategory = c;
      }
    }

    // ---------- วัตถุดิบ ----------
    final rawIng = d?['ingredients'];
    List<Map<String, String>> ingData;
    if (rawIng is List && rawIng.isNotEmpty) {
      ingData = rawIng
          .whereType<Map>()
          .map<Map<String, String>>((e) => {
                'name': '${e['name'] ?? ''}',
                'amount': '${e['amount'] ?? ''}',
              })
          .toList();
    } else if (isNew) {
      ingData = [
        {'name': 'ข้าวสวย', 'amount': '1 ถ้วย'},
        {'name': 'ไข่ไก่', 'amount': '2 ฟอง'},
        {'name': 'นมสด', 'amount': '2 ช้อนโต๊ะ'},
        {'name': 'ซีอิ๊วขาว', 'amount': '1 ช้อนชา'},
        {'name': 'ต้นหอมซอย', 'amount': '1 ช้อนโต๊ะ'},
      ];
    } else {
      ingData = [
        {'name': '', 'amount': ''}
      ];
    }
    for (var item in ingData) {
      ingredients.add({
        'name': TextEditingController(text: item['name']),
        'amount': TextEditingController(text: item['amount']),
      });
    }

    // ---------- ขั้นตอน ----------
    // อ่าน description เป็นหลัก (รองรับ desc ของเก่าด้วย)
    final rawSteps = d?['steps'];
    List<Map<String, String>> stepData;
    if (rawSteps is List && rawSteps.isNotEmpty) {
      stepData = rawSteps
          .whereType<Map>()
          .map<Map<String, String>>((e) => {
                'title': '${e['title'] ?? ''}',
                'description': '${e['description'] ?? e['desc'] ?? ''}',
              })
          .toList();
    } else if (isNew) {
      stepData = [
        {
          'title': 'ผสมไข่ให้เข้ากัน',
          'description':
              'ตอกไข่ใส่ชามที่ใช้กับไมโครเวฟได้ เติมนมและซีอิ๊วขาว ตีด้วยส้อมให้เข้ากัน'
        },
        {
          'title': 'เข้าไมโครเวฟทีละช่วง',
          'description':
              'ใช้ไฟ 600 วัตต์ 45 วินาที นำออกมาคน แล้วอุ่นต่อครั้งละ 20 วินาทีจนไข่สุกทั่ว'
        },
        {
          'title': 'จัดจาน พร้อมอิ่ม',
          'description':
              'อุ่นข้าวสวย 1 นาที ตักไข่ราดบนข้าว โรยต้นหอม พักให้คลายร้อนก่อนรับประทาน'
        },
      ];
    } else {
      stepData = [
        {'title': '', 'description': ''}
      ];
    }
    for (var s in stepData) {
      steps.add({
        'title': TextEditingController(text: s['title']),
        'description': TextEditingController(text: s['description']),
      });
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    descController.dispose();
    otherEqController.dispose();
    timeController.dispose();
    priceController.dispose();
    servingsController.dispose();
    for (var i in ingredients) {
      i['name']?.dispose();
      i['amount']?.dispose();
    }
    for (var s in steps) {
      s['title']?.dispose();
      s['description']?.dispose();
    }
    super.dispose();
  }

  void saveData() {
    if (!_formKey.currentState!.validate()) return;

    // ตัดแถวที่ปล่อยว่างทั้งแถวออก
    final List<Map<String, String>> finalIngredients = ingredients
        .map((i) => {
              'name': i['name']!.text.trim(),
              'amount': i['amount']!.text.trim(),
            })
        .where((i) => i['name']!.isNotEmpty || i['amount']!.isNotEmpty)
        .toList();

    final List<Map<String, String>> finalSteps = steps
        .map((s) => {
              'title': s['title']!.text.trim(),
              'description': s['description']!.text.trim(),
            })
        .where((s) => s['title']!.isNotEmpty || s['description']!.isNotEmpty)
        .toList();

    final other = otherEqController.text.trim();
    final List<String> equipmentList = [
      if (useMicrowave) 'ไมโครเวฟ',
      if (useRiceCooker) 'หม้อหุงข้าว',
      if (useElectricPot) 'หม้อไฟฟ้า',
      if (other.isNotEmpty) other,
    ];

    final servings = servingsController.text.trim().isEmpty
        ? '1'
        : servingsController.text.trim();

    final Map<String, dynamic> result = {
      'name': nameController.text.trim(),
      'description': descController.text.trim(),
      'otherEquipment': other,
      'time': '${timeController.text.trim()} นาที',
      'price': '฿${priceController.text.trim()}',
      'servings': servings,
      'category': selectedCategory,
      // equipment เป็นข้อความ (ใช้แสดงในการ์ดหน้าหลัก)
      'equipment':
          equipmentList.isEmpty ? '$servings ที่' : equipmentList.join(' · '),
      // equipmentList เป็นลิสต์ (ใช้แสดงแท็กและโหลดกลับมาแก้ไข)
      'equipmentList': equipmentList,
      'ingredients': finalIngredients,
      'steps': finalSteps,
      'imageChanged': _imageChanged,
      'image': _imageBytes,
    };

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(duration: Duration(seconds: 1), content: Text('บันทึกข้อมูลเรียบร้อย')),
    );

    Navigator.pop(context, result);
  }

  Future<void> _changeImage() async {
    final choice = await RecipeImagePicker.choose(
      context,
      hasImage: _hasImage,
    );
    if (choice == null || !mounted) return;
    setState(() {
      _imageBytes = choice.removed ? null : choice.bytes;
      _imageChanged = true;
    });
  }

  InputDecoration inputStyle() {
    return InputDecoration(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: borderColor)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: borderColor)),
    );
  }

  Widget infoBanner() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFCEFE6),
        border: Border.all(color: const Color(0x66C65A2B)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: primaryColor, size: 18),
          const SizedBox(width: 8),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('แก้ไขสูตรที่เผยแพร่แล้ว',
                    style:
                        TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                SizedBox(height: 2),
                Text(
                    'เฉพาะเจ้าของสูตรเท่านั้นที่แก้ไขได้ การเปลี่ยนแปลงจะแสดงเมื่อบันทึก',
                    style: TextStyle(fontSize: 10, color: Colors.grey)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kFormPageMaxWidth),
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              InkWell(
                                onTap: () => Navigator.pop(context),
                                child: const Icon(Icons.arrow_back),
                              ),
                              const SizedBox(width: 10),
                              const Text('แก้ไขสูตรของฉัน',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          infoBanner(),
                          const SizedBox(height: 15),

                          const Text('ชื่อสูตรอาหาร *',
                              style: TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 5),
                          TextFormField(
                            controller: nameController,
                            style: const TextStyle(fontSize: 11),
                            decoration: inputStyle(),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'กรุณากรอกชื่อสูตร'
                                : null,
                          ),
                          const SizedBox(height: 15),

                          const Text('รูปอาหาร',
                              style: TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 5),
                          Container(
                            height: _hasImage ? 160 : 100,
                            width: double.infinity,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0EAE1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: _imageBytes != null
                                ? Image.memory(_imageBytes!,
                                    fit: BoxFit.cover, gaplessPlayback: true)
                                : _hasImage
                                ? Image.network(_imageUrl!,
                                    fit: BoxFit.cover, gaplessPlayback: true)
                                : const Center(
                                    child: Icon(Icons.fastfood,
                                        size: 30, color: Colors.grey)),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _changeImage,
                            icon: const Icon(Icons.image_outlined,
                                size: 16, color: Colors.black),
                            style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(38)),
                            label: const Text('เปลี่ยนรูปอาหาร',
                                style: TextStyle(
                                    fontSize: 11, color: Colors.black)),
                          ),
                          const SizedBox(height: 15),

                          const Text('คำอธิบาย',
                              style: TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 5),
                          TextFormField(
                            controller: descController,
                            maxLines: 2,
                            style: const TextStyle(fontSize: 11),
                            decoration: inputStyle(),
                          ),
                          const SizedBox(height: 15),

                          const Text('อุปกรณ์ที่ใช้ *',
                              style: TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 8,
                            children: [
                              ChoiceChip(
                                label: const Text('ไมโครเวฟ',
                                    style: TextStyle(fontSize: 10)),
                                selected: useMicrowave,
                                onSelected: (val) =>
                                    setState(() => useMicrowave = val),
                              ),
                              ChoiceChip(
                                label: const Text('หม้อหุงข้าว',
                                    style: TextStyle(fontSize: 10)),
                                selected: useRiceCooker,
                                onSelected: (val) =>
                                    setState(() => useRiceCooker = val),
                              ),
                              ChoiceChip(
                                label: const Text('หม้อไฟฟ้า',
                                    style: TextStyle(fontSize: 10)),
                                selected: useElectricPot,
                                onSelected: (val) =>
                                    setState(() => useElectricPot = val),
                              ),
                            ],
                          ),
                          const SizedBox(height: 15),

                          const Text('อุปกรณ์อื่น ๆ',
                              style: TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 5),
                          TextFormField(
                              controller: otherEqController,
                              style: const TextStyle(fontSize: 11),
                              decoration: inputStyle()),
                          const SizedBox(height: 15),

                          const Row(
                            children: [
                              Expanded(
                                  child: Text('เวลา (นาที) *',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold))),
                              SizedBox(width: 10),
                              Expanded(
                                  child: Text('งบต่อที่ (บาท) *',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold))),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Expanded(
                                  child: TextFormField(
                                      controller: timeController,
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(fontSize: 11),
                                      decoration: inputStyle())),
                              const SizedBox(width: 10),
                              Expanded(
                                  child: TextFormField(
                                      controller: priceController,
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(fontSize: 11),
                                      decoration: inputStyle())),
                            ],
                          ),
                          const SizedBox(height: 15),

                          const Row(
                            children: [
                              Expanded(
                                  child: Text('ประเภท *',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold))),
                              SizedBox(width: 10),
                              Expanded(
                                  child: Text('จำนวนที่ *',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold))),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: selectedCategory,
                                  items: categories
                                      .map((c) => DropdownMenuItem(
                                          value: c,
                                          child: Text(c,
                                              style: const TextStyle(
                                                  fontSize: 11))))
                                      .toList(),
                                  onChanged: (val) =>
                                      setState(() => selectedCategory = val!),
                                  decoration: inputStyle(),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                  child: TextFormField(
                                      controller: servingsController,
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(fontSize: 11),
                                      decoration: inputStyle())),
                            ],
                          ),
                          const SizedBox(height: 20),

                          const Text('วัตถุดิบ *',
                              style: TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.bold)),
                          const Text('ระบุปริมาณให้ครบ · สูตรนี้สำหรับ 1 ที่',
                              style:
                                  TextStyle(fontSize: 9, color: Colors.grey)),
                          const SizedBox(height: 8),
                          ...ingredients.asMap().entries.map((entry) {
                            int index = entry.key;
                            var item = entry.value;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                      flex: 3,
                                      child: TextFormField(
                                          controller: item['name'],
                                          style: const TextStyle(fontSize: 11),
                                          decoration: inputStyle())),
                                  const SizedBox(width: 8),
                                  Expanded(
                                      flex: 2,
                                      child: TextFormField(
                                          controller: item['amount'],
                                          style: const TextStyle(fontSize: 11),
                                          decoration: inputStyle())),
                                  IconButton(
                                    icon: const Icon(
                                        Icons.remove_circle_outline,
                                        color: Colors.grey,
                                        size: 18),
                                    onPressed: () => setState(
                                        () => ingredients.removeAt(index)),
                                  ),
                                ],
                              ),
                            );
                          }),
                          OutlinedButton.icon(
                            onPressed: () => setState(() => ingredients.add({
                                  'name': TextEditingController(),
                                  'amount': TextEditingController()
                                })),
                            icon: const Icon(Icons.add,
                                size: 16, color: Colors.black),
                            style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(38)),
                            label: const Text('เพิ่มวัตถุดิบ',
                                style: TextStyle(
                                    fontSize: 11, color: Colors.black)),
                          ),
                          const SizedBox(height: 20),

                          const Text('ขั้นตอนการทำ *',
                              style: TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.bold)),
                          const Text('เรียงตามลำดับ · อย่างน้อย 1 ขั้นตอน',
                              style:
                                  TextStyle(fontSize: 9, color: Colors.grey)),
                          const SizedBox(height: 8),
                          ...steps.asMap().entries.map((entry) {
                            int index = entry.key;
                            var s = entry.value;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border.all(color: borderColor),
                                  borderRadius: BorderRadius.circular(8)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text('ขั้นตอนที่ ${index + 1}',
                                          style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold)),
                                      InkWell(
                                        onTap: () => setState(
                                            () => steps.removeAt(index)),
                                        child: const Icon(
                                            Icons.delete_outline,
                                            size: 16,
                                            color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  const Text('หัวข้อ',
                                      style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 4),
                                  TextFormField(
                                      controller: s['title'],
                                      style: const TextStyle(fontSize: 11),
                                      decoration: inputStyle()),
                                  const SizedBox(height: 8),
                                  const Text('วิธีทำ',
                                      style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 4),
                                  TextFormField(
                                      controller: s['description'],
                                      maxLines: 3,
                                      style: const TextStyle(fontSize: 11),
                                      decoration: inputStyle()),
                                ],
                              ),
                            );
                          }),
                          OutlinedButton.icon(
                            onPressed: () => setState(() => steps.add({
                                  'title': TextEditingController(),
                                  'description': TextEditingController()
                                })),
                            icon: const Icon(Icons.add,
                                size: 16, color: Colors.black),
                            style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(38)),
                            label: const Text('เพิ่มขั้นตอน',
                                style: TextStyle(
                                    fontSize: 11, color: Colors.black)),
                          ),
                          const SizedBox(height: 20),

                          ElevatedButton(
                            onPressed: saveData,
                            style: ElevatedButton.styleFrom(
                                backgroundColor: primaryColor,
                                minimumSize: const Size.fromHeight(42)),
                            child: const Text('บันทึกการเปลี่ยนแปลง',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 12)),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(42)),
                            child: const Text('ยกเลิกการแก้ไข',
                                style: TextStyle(
                                    color: Colors.black, fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const AppBottomNav(currentIndex: 3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}