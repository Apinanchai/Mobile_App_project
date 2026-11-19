import 'dart:async';
import 'recipe_content.dart';
import 'recipe_social_actions.dart';
import 'favorite_store.dart';
import '../services/api.dart';
import 'saved_favorite_screen.dart';
import 'user_profile_screen.dart';
import 'package:flutter/material.dart';
import 'recipe_detail_screen.dart';
import 'add_recipe_screen.dart';

class SearchResultsScreen extends StatefulWidget {
  final String initialQuery;

  const SearchResultsScreen({super.key, this.initialQuery = 'ไข่'});

  @override
  State<SearchResultsScreen> createState() => _SearchResultsScreenState();
}

class _SearchResultsScreenState extends State<SearchResultsScreen> {
  static const Color primary = Color(0xFFC65A2B);
  static const Color background = Color(0xFFFAF6F0);
  static const Color textColor = Color(0xFF302B27);
  static const Color secondary = Color(0xFF81776D);
  static const Color border = Color(0xFFE5DDD3);
  static const Color beige = Color(0xFFF0EAE1);

  late final TextEditingController _searchController;

  Set<String> selectedFilters = {};

  bool sortAscending = true;

  // ผลค้นหาจาก backend (GET /api/recipes?q=) — ค้นทั้งชื่อสูตรและวัตถุดิบ ของทุกคน
  List<Map<String, dynamic>> recipes = [];
  bool _loading = true;
  String? _error;
  Timer? _debounce;

  // ตัวเลือกตัวกรอง (ประเภท/อุปกรณ์ ดึงจากระบบ ให้ตรงกับ backend)
  List<String> get equipmentOptions => Lookups.equipmentNames;
  List<String> get categoryOptions => ['ทั้งหมด', ...Lookups.categoryNames];
  static const budgetOptions = ['ทุกงบ', 'ไม่เกิน ฿40', 'ไม่เกิน ฿60'];
  static const timeOptions = ['ทุกช่วงเวลา', 'ไม่เกิน 15 นาที'];

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialQuery);
    _search();
  }

  /// แปลงสูตรจาก API ให้อยู่ในรูปที่หน้านี้ใช้ (price เป็นตัวเลข ฯลฯ)
  Map<String, dynamic> _forSearch(Map<String, String> r) => {
    ...r,
    'price': RecipeMapper.intOf(r, 'price'),
    'serving': '${r['servings'] ?? 1} ที่',
    'easy': r['isEasy'] == 'true',
    'equipmentList': RecipeContent.equipmentList(r),
  };

  Future<void> _search() async {
    setState(() => _loading = true);
    try {
      final list = await RecipeApi.listAll(q: _searchController.text.trim());
      if (!mounted) return;
      setState(() {
        recipes = list.map(_forSearch).toList();
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'ค้นหาไม่สำเร็จ';
        _loading = false;
      });
    }
  }

  /// พิมพ์แล้วรอ 0.4 วินาทีค่อยค้น (ไม่ยิง API ทุกตัวอักษร)
  void _searchSoon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _search);
  }

  bool _matchesFilters(Map<String, dynamic> recipe, Set<String> filters) {
    final equipment = equipmentOptions.where(filters.contains).toList();
    final categories = categoryOptions.where(filters.contains).toList();
    final budgets = budgetOptions.where(filters.contains).toList();
    final times = timeOptions.where(filters.contains).toList();

    final recipeEquipment = (recipe['equipmentList'] as List?) ?? const [];
    final matchEquipment =
        equipment.isEmpty || equipment.any(recipeEquipment.contains);

    final matchCategory =
        categories.isEmpty ||
        categories.contains('ทั้งหมด') ||
        categories.contains(recipe['category']);

    final price = recipe['price'] as int;
    final matchBudget =
        budgets.isEmpty ||
        budgets.contains('ทุกงบ') ||
        (budgets.contains('ไม่เกิน ฿40') && price <= 40) ||
        (budgets.contains('ไม่เกิน ฿60') && price <= 60);

    final minutes = RecipeMapper.intOf(recipe, 'time');
    final matchTime =
        times.isEmpty ||
        times.contains('ทุกช่วงเวลา') ||
        (times.contains('ไม่เกิน 15 นาที') && minutes <= 15);

    return matchEquipment && matchCategory && matchBudget && matchTime;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get filteredRecipes {
    final result = recipes
        .where((recipe) => _matchesFilters(recipe, selectedFilters))
        .toList();

    if (!sortAscending) {
      result.sort((a, b) => b['price'].compareTo(a['price']));
    } else {
      result.sort((a, b) => a['price'].compareTo(b['price']));
    }

    return result;
  }

  void _toggleFilter(String filter) {
    setState(() {
      if (selectedFilters.contains(filter)) {
        selectedFilters.remove(filter);
      } else {
        selectedFilters.add(filter);
      }
    });
  }

  void _showFilterSheet() {
    final tempFilters = Set<String>.from(selectedFilters);
    final equipmentOptions = this.equipmentOptions;
    final categoryOptions = this.categoryOptions;

    void selectOption(Set<String> filters, List<String> group, String value) {
      // ถ้ากลุ่มนี้คือ 'อุปกรณ์' ให้รองรับการเลือกหลายอันได้ (Multi-select)
      if (identical(group, equipmentOptions)) {
        if (filters.contains(value)) {
          filters.remove(value);
        } else {
          filters.add(value);
        }
      } else {
        // กลุ่มอื่น (ประเภทอาหาร, งบประมาณ, เวลาทำ) ยังคงเลือกได้ทีละอันเหมือนเดิม
        filters.removeWhere((item) => group.contains(item));
        filters.add(value);
      }
    }

    Widget buildOptions(
      String title,
      List<String> options,
      StateSetter updateSheet,
    ) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),

          const SizedBox(height: 9),

          Wrap(
            spacing: 7,
            runSpacing: 8,
            children: options.map((option) {
              final isSelected = tempFilters.contains(option);

              return ChoiceChip(
                label: Text(option),
                selected: isSelected,
                showCheckmark: true,
                checkmarkColor: primary,

                labelStyle: TextStyle(
                  fontSize: 12,
                  color: isSelected ? primary : secondary,
                  fontWeight: FontWeight.w500,
                ),

                selectedColor: const Color(0xFFF9E9DD),
                backgroundColor: Colors.white,

                side: BorderSide(color: isSelected ? primary : border),

                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),

                onSelected: (_) {
                  updateSheet(() {
                    selectOption(tempFilters, options, option);
                  });
                },
              );
            }).toList(),
          ),
        ],
      );
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,

      builder: (context) {
        return StatefulBuilder(
          builder: (context, updateSheet) {
            return Container(
              decoration: const BoxDecoration(
                color: background,
                borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
              ),

              child: SafeArea(
                top: false,

                child: Padding(
                  padding: const EdgeInsets.fromLTRB(19, 12, 19, 16),

                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      // Handle
                      Center(
                        child: Container(
                          width: 42,
                          height: 4,
                          decoration: BoxDecoration(
                            color: border,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),

                      const SizedBox(height: 17),

                      // Header
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'เลือกให้ตรงกับครัวของคุณ',

                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                            ),
                          ),

                          IconButton(
                            onPressed: () {
                              Navigator.pop(context);
                            },

                            icon: const Icon(Icons.close, color: textColor),
                          ),
                        ],
                      ),

                      const SizedBox(height: 2),

                      const Text(
                        'เลือกหลายอุปกรณ์ได้ · งบประมาณต่อ 1 ที่',

                        style: TextStyle(fontSize: 12, color: secondary),
                      ),

                      const SizedBox(height: 15),

                      // Equipment
                      buildOptions('อุปกรณ์', equipmentOptions, updateSheet),

                      const SizedBox(height: 13),

                      // Category
                      buildOptions('ประเภทอาหาร', categoryOptions, updateSheet),

                      const SizedBox(height: 13),

                      // Budget
                      buildOptions('งบประมาณ', budgetOptions, updateSheet),

                      const SizedBox(height: 13),

                      // Cooking time
                      buildOptions('เวลาทำ', timeOptions, updateSheet),

                      const SizedBox(height: 14),

                      // Apply button
                      SizedBox(
                        width: double.infinity,
                        height: 45,

                        child: ElevatedButton(
                          onPressed: () {
                            setState(() {
                              selectedFilters = Set<String>.from(tempFilters);
                            });

                            Navigator.pop(context);
                          },

                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: Colors.white,
                            elevation: 0,

                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),

                          child: Text(
                            'แสดง ${recipes.where((recipe) => _matchesFilters(recipe, tempFilters)).length} สูตร',

                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 7),

                      // Clear filters
                      SizedBox(
                        width: double.infinity,
                        height: 45,

                        child: OutlinedButton(
                          onPressed: () {
                            updateSheet(() {
                              tempFilters.clear();
                              tempFilters.add('ทั้งหมด');
                              tempFilters.add('ทุกงบ');
                              tempFilters.add('ทุกช่วงเวลา');
                            });
                          },

                          style: OutlinedButton.styleFrom(
                            foregroundColor: textColor,
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: border),

                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),

                          child: const Text(
                            'ล้างตัวกรองทั้งหมด',

                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFilterChip(String label) {
    final isSelected = selectedFilters.contains(label);

    return Padding(
      padding: const EdgeInsets.only(right: 8),

      child: FilterChip(
        label: Text(label),

        selected: isSelected,

        showCheckmark: true,
        checkmarkColor: primary,

        labelStyle: TextStyle(
          fontSize: 13,
          color: isSelected ? primary : secondary,
          fontWeight: FontWeight.w600,
        ),

        selectedColor: const Color(0xFFF9E9DD),
        backgroundColor: Colors.white,

        side: BorderSide(color: isSelected ? primary : border),

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),

        onSelected: (_) => _toggleFilter(label),
      ),
    );
  }

  Widget _buildIllustration({bool large = false, Map? recipe}) {
    if (RecipeContent.hasImage(recipe)) {
      return Container(
        height: large ? 115 : 76,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: beige,
          borderRadius: BorderRadius.circular(17),
        ),
        child: RecipeContent.image(recipe),
      );
    }
    return Container(
      height: large ? 115 : 76,
      width: double.infinity,

      decoration: BoxDecoration(
        color: beige,
        borderRadius: BorderRadius.circular(17),
      ),

      child: Center(
        child: SizedBox(
          width: large ? 180 : 85,
          height: large ? 90 : 65,

          child: Stack(
            alignment: Alignment.center,

            children: [
              Container(
                width: large ? 170 : 85,
                height: large ? 78 : 48,

                decoration: BoxDecoration(
                  color: const Color(0xFFFFFDF8),
                  borderRadius: BorderRadius.circular(100),

                  boxShadow: const [
                    BoxShadow(
                      color: Color(0xFFD9D0C3),
                      offset: Offset(0, 4),
                      blurRadius: 1,
                    ),
                  ],
                ),
              ),

              Container(
                width: large ? 135 : 68,
                height: large ? 58 : 36,

                decoration: BoxDecoration(
                  color: const Color(0xFFF7EBD2),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),

              Positioned(
                left: large ? 40 : 19,
                top: large ? 24 : 17,

                child: Container(
                  width: large ? 26 : 16,
                  height: large ? 26 : 16,

                  decoration: const BoxDecoration(
                    color: Color(0xFFEAB447),
                    shape: BoxShape.circle,
                  ),
                ),
              ),

              Positioned(
                right: large ? 36 : 16,
                top: large ? 27 : 20,

                child: Transform.rotate(
                  angle: 0.3,

                  child: Container(
                    width: large ? 31 : 20,
                    height: large ? 34 : 22,

                    decoration: BoxDecoration(
                      color: const Color(0xFFD9AD7D),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),

              Positioned(
                top: large ? 10 : 9,
                right: large ? 60 : 27,

                child: const Icon(
                  Icons.eco,
                  color: Color(0xFF6E8B5C),
                  size: 17,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTag(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),

      decoration: BoxDecoration(
        color: beige,
        borderRadius: BorderRadius.circular(8),
      ),

      child: Text(
        label,

        style: const TextStyle(
          fontSize: 11,
          color: secondary,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildBookmark(Map<String, dynamic> recipe) {
    final isSaved = FavoriteStore.isSaved(recipe);

    return IconButton(
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,

      onPressed: () {
        FavoriteStore.toggle(recipe).catchError((_) {
          if (mounted) setState(() {});
        });
        setState(() {});
      },

      icon: Icon(
        isSaved ? Icons.bookmark : Icons.bookmark_border,

        size: 23,
        color: isSaved ? primary : secondary,
      ),
    );
  }

  void _openRecipe(Map<String, dynamic> recipe) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RecipeDetailScreen(recipe: recipe),
      ),
    ).then((_) {
      if (mounted) _search();
    });
  }

  Map<String, String> _toStringMap(Map<String, dynamic> recipe) {
    return recipe.map((key, value) => MapEntry(key, value?.toString() ?? ''));
  }

  Widget _buildLargeCard(Map<String, dynamic> recipe) {
    final isSaved = FavoriteStore.isSaved(recipe);
    final recipeName = recipe['name']?.toString() ?? '';
    final stringRecipe = _toStringMap(recipe);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: border, width: 1.3),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(25),
        child: InkWell(
          onTap: () => _openRecipe(recipe),
          borderRadius: BorderRadius.circular(25),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 220,
                  width: double.infinity,
                  child: _buildIllustration(large: true, recipe: recipe),
                ),
                const SizedBox(height: 12),
                Text(
                  recipeName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${recipe['time']}  ·  ฿${recipe['price']}',
                  style: const TextStyle(fontSize: 14, color: secondary),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        recipe['author']?.toString() ?? '',
                        style: const TextStyle(fontSize: 13, color: secondary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      onPressed: () {
                        FavoriteStore.toggle(recipe).catchError((_) {
                          if (mounted) setState(() {});
                        });
                        setState(() {});
                      },
                      icon: Icon(
                        isSaved ? Icons.bookmark : Icons.bookmark_border,
                        color: isSaved ? primary : secondary,
                        size: 21,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 12, color: border),
                RecipeSocialActions(
                  key: ValueKey(
                    'search-large-social-${recipe['id'] ?? recipeName}',
                  ),
                  recipeName: recipeName,
                  recipe: stringRecipe,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSmallCard(Map<String, dynamic> recipe) {
    final isSaved = FavoriteStore.isSaved(recipe);
    final recipeName = recipe['name']?.toString() ?? '';
    final stringRecipe = _toStringMap(recipe);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: border, width: 1.3),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(25),
        child: InkWell(
          onTap: () => _openRecipe(recipe),
          borderRadius: BorderRadius.circular(25),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 105,
                  height: 105,
                  child: _buildIllustration(large: false, recipe: recipe),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipeName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        '${recipe['time']}  ·  ฿${recipe['price']}',
                        style: const TextStyle(fontSize: 14, color: secondary),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              recipe['author']?.toString() ?? '',
                              style: const TextStyle(
                                fontSize: 13,
                                color: secondary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            onPressed: () {
                              FavoriteStore.toggle(recipe).catchError((_) {
                                if (mounted) setState(() {});
                              });
                              setState(() {});
                            },
                            icon: Icon(
                              isSaved ? Icons.bookmark : Icons.bookmark_border,
                              color: isSaved ? primary : secondary,
                              size: 21,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 12, color: border),
                      RecipeSocialActions(
                        key: ValueKey(
                          'search-small-social-${recipe['id'] ?? recipeName}',
                        ),
                        recipeName: recipeName,
                        recipe: stringRecipe,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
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
            return Expanded(
              child: InkWell(
                onTap: () {
                  if (index == 0) {
                    Navigator.pop(context); // กลับไปหน้าหลัก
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
                  } else if (index == 2) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AddRecipeScreen(),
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
                  }
                },
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      items[index]['icon'] as IconData,
                      size: 23,
                      color: secondary,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      items[index]['label'] as String,
                      style: const TextStyle(
                        fontSize: 10,
                        color: secondary,
                        fontWeight: FontWeight.normal,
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

  @override
  Widget build(BuildContext context) {
    final results = filteredRecipes;

    return Scaffold(
      backgroundColor: background,

      bottomNavigationBar: _buildBottomNavigation(),

      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),

                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        // Header
                        Row(
                          children: [
                            IconButton(
                              onPressed: () {
                                Navigator.pop(context);
                              },

                              icon: const Icon(
                                Icons.arrow_back,
                                color: textColor,
                                size: 25,
                              ),

                              padding: EdgeInsets.zero,

                              constraints: const BoxConstraints(
                                minWidth: 35,
                                minHeight: 40,
                              ),
                            ),

                            const SizedBox(width: 7),

                            const Text(
                              'ค้นหาสูตรอาหาร',

                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 15),

                        // Search field
                        TextField(
                          controller: _searchController,

                          onChanged: (value) {
                            setState(() {});
                            _searchSoon();
                          },

                          onSubmitted: (value) {
                            _debounce?.cancel();
                            _search();
                          },

                          decoration: InputDecoration(
                            hintText: 'ค้นหาเมนูหรือวัตถุดิบ',

                            hintStyle: const TextStyle(
                              color: secondary,
                              fontSize: 14,
                            ),

                            prefixIcon: const Icon(
                              Icons.search,
                              color: secondary,
                              size: 21,
                            ),

                            suffixIcon: IconButton(
                              onPressed: () {
                                setState(() {
                                  _searchController.clear();
                                });
                                _search();
                              },

                              icon: const Icon(
                                Icons.close,
                                color: primary,
                                size: 21,
                              ),
                            ),

                            filled: true,
                            fillColor: Colors.white,

                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 12,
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

                        const SizedBox(height: 13),

                        // Active filters
                        if (selectedFilters.isNotEmpty) ...[
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: selectedFilters
                                  .where(
                                    (filter) =>
                                        filter != 'ทั้งหมด' &&
                                        filter != 'ทุกงบ' &&
                                        filter != 'ทุกช่วงเวลา',
                                  )
                                  .map((filter) => _buildFilterChip(filter))
                                  .toList(),
                            ),
                          ),
                          const SizedBox(height: 18),
                        ],

                        // Results heading
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,

                                children: [
                                  Text(
                                    _searchController.text.trim().isEmpty
                                        ? 'สูตรอาหารทั้งหมด (${results.length} สูตร)'
                                        : 'พบ ${results.length} สูตรสำหรับ "${_searchController.text}"',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: textColor,
                                    ),
                                  ),

                                  const SizedBox(height: 5),

                                  Text(
                                    sortAscending
                                        ? 'เรียงตาม: เกี่ยวข้องมากที่สุด'
                                        : 'เรียงตาม: เกี่ยวข้องน้อยที่สุด',

                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: secondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Filter and Sort buttons
                            Row(
                              mainAxisSize: MainAxisSize.min,

                              children: [
                                IconButton(
                                  onPressed: _showFilterSheet,

                                  icon: const Icon(
                                    Icons.tune,
                                    color: primary,
                                    size: 22,
                                  ),
                                ),

                                IconButton(
                                  onPressed: () {
                                    setState(() {
                                      sortAscending = !sortAscending;
                                    });
                                  },

                                  // ไอคอนและสีให้สะท้อนสถานะการเรียงลำดับ
                                  icon: Icon(
                                    sortAscending
                                        ? Icons
                                              .arrow_downward // มากไปน้อย
                                        : Icons.arrow_upward, // น้อยไปมาก
                                    color: primary,
                                    size: 23,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),

                        const SizedBox(height: 13),

                        // Search result cards
                        if (_loading)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 40),
                            child: Center(
                              child: CircularProgressIndicator(color: primary),
                            ),
                          )
                        else if (_error != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 40),
                            child: Column(
                              children: [
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: secondary),
                                ),
                                TextButton(
                                  onPressed: _search,
                                  child: const Text('ลองใหม่'),
                                ),
                              ],
                            ),
                          )
                        else if (results.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 55),

                            child: Column(
                              children: [
                                Icon(
                                  Icons.search_off,
                                  color: secondary,
                                  size: 50,
                                ),

                                SizedBox(height: 12),

                                Text(
                                  'ไม่พบสูตรอาหารที่ค้นหา',

                                  style: TextStyle(
                                    fontSize: 16,
                                    color: secondary,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else ...[
                          _buildLargeCard(results.first),

                          ...results
                              .skip(1)
                              .map((recipe) => _buildSmallCard(recipe)),
                        ],

                        const SizedBox(height: 10),

                        if (results.isNotEmpty)
                          const Center(
                            child: Text(
                              'ครบทุกสูตรแล้ว · ลองเปลี่ยนตัวกรองเพื่อดูเมนูเพิ่ม',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 11, color: secondary),
                            ),
                          ),

                        const SizedBox(height: 15),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
