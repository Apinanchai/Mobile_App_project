import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'page_width.dart';
import 'add_recipe_step_screen.dart';
import 'recipe_image_picker.dart';
import 'home_feed_screen.dart';
import 'user_profile_screen.dart';
import 'saved_favorite_screen.dart';

class AddRecipeScreen extends StatefulWidget {
  const AddRecipeScreen({super.key});

  @override
  State<AddRecipeScreen> createState() => _AddRecipeScreenState();
}

class _AddRecipeScreenState extends State<AddRecipeScreen> {
  static const Color primary = Color(0xFFC65A2B);
  static const Color background = Color(0xFFFAF6F0);
  static const Color textColor = Color(0xFF302B27);
  static const Color secondary = Color(0xFF81776D);
  static const Color border = Color(0xFFE5DDD3);
  static const Color beige = Color(0xFFF0EAE1);

  final _formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final descriptionController = TextEditingController();
  final equipmentController = TextEditingController();
  final timeController = TextEditingController();
  final priceController = TextEditingController();
  final servingsController = TextEditingController();

  final Set<String> selectedEquipment = {'ไมโครเวฟ'};

  String selectedCategory = 'จานข้าว';

  // รูปอาหารที่ผู้ใช้เลือก (ไม่บังคับ)
  Uint8List? _imageBytes;

  // ตรงกับอุปกรณ์ในระบบ (GET /api/lookups)
  final List<String> equipmentOptions = [
    'ไมโครเวฟ',
    'หม้อหุงข้าว',
    'หม้อไฟฟ้า',
    'กระทะ',
    'ไม่ใช้ความร้อน',
  ];

  @override
  void dispose() {
    nameController.dispose();
    descriptionController.dispose();
    equipmentController.dispose();
    timeController.dispose();
    priceController.dispose();
    servingsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kFormPageMaxWidth),
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(17, 12, 17, 20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHeader(),
                          const SizedBox(height: 18),
                          _buildProgress(),
                          const SizedBox(height: 18),
                          const Text(
                            'เมนูประจำตัวของคุณ อาจเป็นเมนูโปรดของใครอีกคน',
                            style: TextStyle(fontSize: 10, color: secondary),
                          ),
                          const SizedBox(height: 18),

                          _buildLabel('ชื่อสูตรอาหาร *'),
                          _buildTextField(
                            controller: nameController,
                            hintText: 'เช่น ข้าวกะเพราไก่ไข่ดาว',
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'กรุณากรอกชื่อสูตรอาหาร';
                              }
                              return null;
                            },
                          ),
                          _buildHint('สั้น ชัดเจน และบอกว่าเมนูอะไร · 15/80'),

                          const SizedBox(height: 16),
                          _buildLabel('รูปอาหาร'),
                          _buildFoodImage(),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            height: 40,
                            child: OutlinedButton.icon(
                              onPressed: _changeImage,
                              icon: const Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 17,
                                color: textColor,
                              ),
                              label: const Text(
                                'เพิ่ม / เปลี่ยนรูปอาหาร',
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
                                  borderRadius: BorderRadius.circular(11),
                                ),
                              ),
                            ),
                          ),
                          _buildHint('JPG หรือ PNG ไม่เกิน 5 MB · ไม่บังคับ'),

                          const SizedBox(height: 16),
                          _buildLabel('คำอธิบายสั้น ๆ'),
                          _buildTextField(
                            controller: descriptionController,
                            hintText:
                                'เช่น ไข่นุ่ม ๆ ราดข้าวอุ่น ๆ ทำง่ายไม่ต้องติดเตา',
                            maxLines: 3,
                          ),

                          const SizedBox(height: 16),
                          _buildLabel('อุปกรณ์ที่ใช้ *'),
                          Wrap(
                            spacing: 7,
                            runSpacing: 7,
                            children: equipmentOptions.map((equipment) {
                              final selected = selectedEquipment.contains(
                                equipment,
                              );

                              return InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () {
                                  setState(() {
                                    if (selected) {
                                      selectedEquipment.remove(equipment);
                                    } else {
                                      selectedEquipment.add(equipment);
                                    }
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? const Color(0xFFFBE9DD)
                                        : Colors.white,
                                    border: Border.all(
                                      color: selected ? primary : border,
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (selected) ...[
                                        const Icon(
                                          Icons.check,
                                          size: 12,
                                          color: primary,
                                        ),
                                        const SizedBox(width: 4),
                                      ],
                                      Text(
                                        equipment,
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: selected ? primary : secondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),

                          const SizedBox(height: 15),
                          _buildLabel('อุปกรณ์อื่น ๆ'),
                          _buildTextField(
                            controller: equipmentController,
                            hintText: 'เช่น ชามทนความร้อน, ส้อม, ช้อน',
                          ),

                          const SizedBox(height: 17),
                          Row(
                            children: [
                              Expanded(child: _buildLabel('เวลา (นาที) *')),
                              const SizedBox(width: 10),
                              Expanded(child: _buildLabel('งบต่อที่ (บาท) *')),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _buildTextField(
                                  controller: timeController,
                                  keyboardType: TextInputType.number,
                                  hintText: 'เช่น 10',
                                  validator: _numberValidator,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildTextField(
                                  controller: priceController,
                                  keyboardType: TextInputType.number,
                                  hintText: 'เช่น 35',
                                  validator: _numberValidator,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(child: _buildLabel('ประเภท *')),
                              const SizedBox(width: 10),
                              Expanded(child: _buildLabel('จำนวนที่ *')),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(child: _buildCategoryDropdown()),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildTextField(
                                  controller: servingsController,
                                  keyboardType: TextInputType.number,
                                  hintText: 'เช่น 1',
                                  validator: _numberValidator,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 40,
                            child: ElevatedButton(
                              onPressed: _goToNextStep,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primary,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(11),
                                ),
                              ),
                              child: const Text(
                                'ถัดไป · วัตถุดิบและวิธีทำ',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                _buildBottomNavigation(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _numberValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'กรุณากรอกข้อมูล';
    }
    if (int.tryParse(value.trim()) == null) {
      return 'กรุณากรอกตัวเลข';
    }
    return null;
  }

  Future<void> _changeImage() async {
    final choice = await RecipeImagePicker.choose(
      context,
      hasImage: _imageBytes != null,
    );
    if (choice == null || !mounted) return;
    setState(() => _imageBytes = choice.removed ? null : choice.bytes);
  }

  void _goToNextStep() {
    if (!_formKey.currentState!.validate()) return;

    if (selectedEquipment.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(duration: Duration(seconds: 1), content: Text('กรุณาเลือกอุปกรณ์ที่ใช้')));
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddRecipeStepScreen(
          recipeData: {
            'name': nameController.text,
            'description': descriptionController.text,
            'equipment': selectedEquipment.toList(),
            'otherEquipment': equipmentController.text,
            'time': timeController.text,
            'price': priceController.text,
            'category': selectedCategory,
            'servings': servingsController.text,
            'image': _imageBytes,
          },
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        InkWell(
          onTap: () => Navigator.pop(context),
          child: const Icon(Icons.arrow_back, size: 22),
        ),
        const SizedBox(width: 12),
        const Text(
          'เพิ่มสูตรของคุณ',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
      ],
    );
  }

  Widget _buildProgress() {
    final labels = ['ข้อมูลเมนู', 'วัตถุดิบ / วิธีทำ', 'ตรวจสอบ'];

    return Row(
      children: List.generate(3, (index) {
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index == 2 ? 0 : 7),
            child: Column(
              children: [
                Text(
                  labels[index],
                  style: TextStyle(
                    fontSize: 9,
                    color: index == 0 ? primary : secondary,
                    fontWeight: index == 0
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 9),
                Container(
                  height: 3,
                  decoration: BoxDecoration(
                    color: index == 0 ? primary : border,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    String? hintText,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
      style: const TextStyle(fontSize: 11, color: textColor),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: secondary, fontSize: 11),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 11,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: primary),
        ),
        errorStyle: const TextStyle(fontSize: 9),
      ),
    );
  }

  Widget _buildHint(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(text, style: const TextStyle(fontSize: 9, color: secondary)),
    );
  }

  Widget _buildFoodImage() {
    final photo = _imageBytes;
    if (photo != null) {
      return Container(
        height: 180,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: beige,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Image.memory(photo, fit: BoxFit.cover, gaplessPlayback: true),
      );
    }
    return Container(
      height: 120,
      width: double.infinity,
      decoration: BoxDecoration(
        color: beige,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Center(
        child: SizedBox(
          width: 150,
          height: 90,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 145,
                height: 86,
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
                width: 116,
                height: 66,
                decoration: BoxDecoration(
                  color: const Color(0xFFF5E8C9),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              Container(
                width: 88,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFCF3),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              Positioned(
                left: 37,
                top: 29,
                child: Container(
                  width: 27,
                  height: 27,
                  decoration: const BoxDecoration(
                    color: Color(0xFFECAF45),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Positioned(
                right: 29,
                top: 35,
                child: Transform.rotate(
                  angle: 0.25,
                  child: Container(
                    width: 28,
                    height: 31,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD6AD7C),
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                ),
              ),
              const Positioned(
                right: 49,
                top: 17,
                child: Icon(Icons.eco, color: Color(0xFF6F8C62), size: 18),
              ),
              const Positioned(
                right: 39,
                top: 31,
                child: Icon(Icons.eco, color: Color(0xFF6F8C62), size: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: selectedCategory,
      isExpanded: true,
      icon: const Icon(Icons.keyboard_arrow_down, color: secondary),
      style: const TextStyle(fontSize: 11, color: textColor),
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: border),
        ),
      ),
      items: const [
        DropdownMenuItem(value: 'จานข้าว', child: Text('จานข้าว')),
        DropdownMenuItem(value: 'อาหารเส้น', child: Text('อาหารเส้น')),
        DropdownMenuItem(value: 'ของว่าง', child: Text('ของว่าง')),
        DropdownMenuItem(value: 'เครื่องดื่ม', child: Text('เครื่องดื่ม')),
      ],
      onChanged: (value) {
        if (value != null) {
          setState(() {
            selectedCategory = value;
          });
        }
      },
    );
  }

  Widget _buildBottomNavigation() {
    final List<Map<String, dynamic>> items = [
      {
        'icon': Icons.home_outlined,
        'activeIcon': Icons.home,
        'label': 'หน้าหลัก',
      },
      {
        'icon': Icons.bookmark_border,
        'activeIcon': Icons.bookmark,
        'label': 'บันทึก',
      },
      {
        'icon': Icons.add_circle_outline,
        'activeIcon': Icons.add_circle,
        'label': 'เพิ่มสูตร',
      },
      {
        'icon': Icons.person_outline,
        'activeIcon': Icons.person,
        'label': 'โปรไฟล์',
      },
    ];

    return Container(
      height: 60,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: List.generate(items.length, (index) {
            final bool active = index == 2; // แท็บเพิ่มสูตรเป็น active
            return Expanded(
              child: InkWell(
                onTap: () {
                  if (active) return; // อยู่หน้าเพิ่มสูตรอยู่แล้ว

                  if (index == 0) {
                    Navigator.pushReplacement(
                      context,
                      PageRouteBuilder(
                        pageBuilder: (context, a1, a2) =>
                            const HomeFeedScreen(),
                        transitionDuration: Duration.zero,
                        reverseTransitionDuration: Duration.zero,
                      ),
                    );
                  } else if (index == 1) {
                    Navigator.pushReplacement(
                      context,
                      PageRouteBuilder(
                        pageBuilder: (context, a1, a2) =>
                            const FavoritesScreen(),
                        transitionDuration: Duration.zero,
                        reverseTransitionDuration: Duration.zero,
                      ),
                    );
                  } else if (index == 3) {
                    //  เพิ่มการลิงก์ไปหน้า UserProfileScreen เมื่อกดแท็บโปรไฟล์
                    Navigator.pushReplacement(
                      context,
                      PageRouteBuilder(
                        pageBuilder: (context, a1, a2) =>
                            const UserProfileScreen(),
                        transitionDuration: Duration.zero,
                        reverseTransitionDuration: Duration.zero,
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        duration: const Duration(seconds: 1),
                        content: Text(
                          'หน้า ${items[index]['label']} จะพัฒนาในขั้นตอนถัดไป',
                        ),
                      ),
                    );
                  }
                },
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      (active
                              ? items[index]['activeIcon']
                              : items[index]['icon'])
                          as IconData?,
                      size: 23,
                      color: active ? primary : secondary,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      items[index]['label'] as String,
                      style: TextStyle(
                        fontSize: 10,
                        color: active ? primary : secondary,
                        fontWeight: active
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
