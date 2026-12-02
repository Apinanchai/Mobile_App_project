import 'home_feed_screen.dart';
import 'saved_favorite_screen.dart';
import 'package:flutter/material.dart';
import 'page_width.dart';
import 'review_recipe_screen.dart';
import 'user_profile_screen.dart';

class AddRecipeStepScreen extends StatefulWidget {
  final Map<String, dynamic>? recipeData;

  const AddRecipeStepScreen({super.key, this.recipeData});

  @override
  State<AddRecipeStepScreen> createState() => _AddRecipeStepScreenState();
}

class _AddRecipeStepScreenState extends State<AddRecipeStepScreen> {
  static const Color primary = Color(0xFFC65A2B);
  static const Color background = Color(0xFFFAF6F0);
  static const Color textColor = Color(0xFF302B27);
  static const Color secondary = Color(0xFF81776D);
  static const Color border = Color(0xFFE5DDD3);

  // ดึงจำนวนที่กรอกมาจากหน้าแรก (ถ้าไม่มีให้เป็น '1')
  String get servings => (widget.recipeData?['servings'] ?? '1').toString();

  final List<_IngredientItem> ingredients = [_IngredientItem('', '')];

  final List<_CookingStep> steps = [_CookingStep('', '')];

  @override
  void dispose() {
    for (final item in ingredients) {
      item.dispose();
    }
    for (final step in steps) {
      step.dispose();
    }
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
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(),
                        const SizedBox(height: 22),
                        _buildProgress(),
                        const SizedBox(height: 25),

                        _buildSectionTitle('วัตถุดิบ *'),
                        const SizedBox(height: 9),
                        Text(
                          'ระบุปริมาณให้ครบ · สูตรนี้สำหรับ $servings ที่',
                          style: const TextStyle(
                            fontSize: 11,
                            color: secondary,
                          ),
                        ),
                        const SizedBox(height: 14),

                        _buildIngredients(),
                        const SizedBox(height: 12),
                        _buildAddButton(
                          label: 'เพิ่มวัตถุดิบ',
                          onPressed: _addIngredient,
                        ),

                        const SizedBox(height: 27),
                        _buildSectionTitle('ขั้นตอนการทำ *'),
                        const SizedBox(height: 9),
                        const Text(
                          'เรียงตามลำดับ · อย่าข้ามอย่างน้อย 1 ขั้นตอน',
                          style: TextStyle(fontSize: 11, color: secondary),
                        ),
                        const SizedBox(height: 14),

                        _buildSteps(),
                        const SizedBox(height: 12),
                        _buildAddButton(
                          label: 'เพิ่มขั้นตอน',
                          onPressed: _addStep,
                        ),

                        const SizedBox(height: 20),
                        _buildTip(),
                        const SizedBox(height: 20),

                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            onPressed: _goToNextStep,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primary,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'ถัดไป · ตรวจสอบสูตร',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.pop(context);
                            },
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              side: const BorderSide(color: border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'ย้อนกลับ · ข้อมูลเมนู',
                              style: TextStyle(
                                color: textColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ],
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

  Widget _buildHeader() {
    return Row(
      children: [
        InkWell(
          onTap: () => Navigator.pop(context),
          child: const Icon(Icons.arrow_back, size: 24),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ใส่ความอร่อยลงไป',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                (widget.recipeData?['name'] ?? 'ข้าวไข่ข้นเบคอนสด').toString(),
                style: const TextStyle(fontSize: 11, color: secondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProgress() {
    final labels = ['ข้อมูลเมนู', 'วัตถุดิบ / วิธีทำ', 'ตรวจสอบ'];

    return Row(
      children: List.generate(3, (index) {
        final active = index <= 1;

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index == 2 ? 0 : 7),
            child: Column(
              children: [
                Text(
                  labels[index],
                  style: TextStyle(
                    fontSize: 10,
                    color: index == 1 ? primary : secondary,
                    fontWeight: index == 1
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: active ? primary : border,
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

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.bold,
        color: textColor,
      ),
    );
  }

  Widget _buildIngredients() {
    return Column(
      children: List.generate(ingredients.length, (index) {
        final item = ingredients[index];

        return Padding(
          key: ValueKey(item),
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Expanded(
                flex: 6,
                child: _ingredientField(
                  controller: item.name,
                  hint: 'ชื่อวัตถุดิบ',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: _ingredientField(
                  controller: item.amount,
                  hint: 'ปริมาณ',
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: () => _removeIngredient(index),
                child: const Icon(
                  Icons.remove_circle_outline,
                  color: secondary,
                  size: 23,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _ingredientField({
    required TextEditingController controller,
    required String hint,
  }) {
    return SizedBox(
      height: 49,
      child: TextField(
        controller: controller,
        style: const TextStyle(fontSize: 12, color: textColor),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: secondary, fontSize: 11),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 10,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: primary),
          ),
        ),
      ),
    );
  }

  void _addIngredient() {
    setState(() {
      ingredients.add(_IngredientItem('', ''));
    });
  }

  void _removeIngredient(int index) {
    if (ingredients.length <= 1) return;

    setState(() {
      ingredients[index].dispose();
      ingredients.removeAt(index);
    });
  }

  Widget _buildSteps() {
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: steps.length,
      onReorderItem: (oldIndex, newIndex) {
        setState(() {
          final item = steps.removeAt(oldIndex);
          steps.insert(newIndex, item);
        });
      },
      itemBuilder: (context, index) {
        final step = steps[index];

        return Container(
          key: ObjectKey(step),
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(19),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    child: const Icon(
                      Icons.drag_indicator,
                      color: secondary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'ขั้นตอนที่ ${index + 1}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => _removeStep(index),
                    child: const Icon(
                      Icons.delete_outline,
                      color: secondary,
                      size: 21,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              const Text(
                'หัวข้อ',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 8),
              _stepField(
                controller: step.title,
                hint: 'หัวข้อขั้นตอน',
                maxLines: 1,
              ),
              const SizedBox(height: 14),
              const Text(
                'วิธีทำ',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 8),
              _stepField(
                controller: step.description,
                hint: 'อธิบายวิธีทำ',
                maxLines: 4,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _stepField({
    required TextEditingController controller,
    required String hint,
    required int maxLines,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 12, height: 1.5, color: textColor),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 11, color: secondary),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.all(12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primary),
        ),
      ),
    );
  }

  void _addStep() {
    setState(() {
      steps.add(_CookingStep('', ''));
    });
  }

  void _removeStep(int index) {
    if (steps.length <= 1) return;

    setState(() {
      steps[index].dispose();
      steps.removeAt(index);
    });
  }

  Widget _buildAddButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 49,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.add, color: textColor, size: 22),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: const BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _buildTip() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFFBE9DD),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: primary, size: 21),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'เขียนให้เพื่อนทำตามได้',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'ระบุเวลาและกำลังไฟให้ชัดเจน ใช้ปุ่มเพิ่มเพื่อแทรกรายการ และลากจุดเพื่อเปลี่ยนลำดับขั้นตอน',
                  style: TextStyle(fontSize: 10, height: 1.5, color: textColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _goToNextStep() {
    final hasEmptyIngredient = ingredients.any(
      (item) =>
          item.name.text.trim().isEmpty || item.amount.text.trim().isEmpty,
    );

    final hasEmptyStep = steps.any(
      (step) =>
          step.title.text.trim().isEmpty ||
          step.description.text.trim().isEmpty,
    );

    if (hasEmptyIngredient || hasEmptyStep) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 1), content: Text('กรุณากรอกวัตถุดิบและขั้นตอนให้ครบ')),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReviewRecipeScreen(
          recipeData: widget.recipeData ?? {},
          ingredients: ingredients.map((item) {
            return {'name': item.name.text, 'amount': item.amount.text};
          }).toList(),
          steps: steps.map((step) {
            return {
              'title': step.title.text,
              'description': step.description.text,
            };
          }).toList(),
        ),
      ),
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
                  if (active) return;

                  if (index == 0) {
                    Navigator.of(context).pushAndRemoveUntil(
                      PageRouteBuilder(
                        pageBuilder: (context, a1, a2) =>
                            const HomeFeedScreen(),
                        transitionDuration: Duration.zero,
                        reverseTransitionDuration: Duration.zero,
                      ),
                      (route) => false,
                    );
                  } else if (index == 1) {
                    // เชื่อมไปหน้าบันทึก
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

class _IngredientItem {
  final TextEditingController name;
  final TextEditingController amount;

  _IngredientItem(String name, String amount)
    : name = TextEditingController(text: name),
      amount = TextEditingController(text: amount);

  void dispose() {
    name.dispose();
    amount.dispose();
  }
}

class _CookingStep {
  final TextEditingController title;
  final TextEditingController description;

  _CookingStep(String title, String description)
    : title = TextEditingController(text: title),
      description = TextEditingController(text: description);

  void dispose() {
    title.dispose();
    description.dispose();
  }
}
