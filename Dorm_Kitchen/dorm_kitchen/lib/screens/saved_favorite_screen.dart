import 'package:flutter/material.dart';
import 'favorite_store.dart';
import 'recipe_content.dart';
import 'recipe_detail_screen.dart';
import 'app_bottom_nav.dart';
import 'recipe_social_actions.dart';
import '../services/api.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  int _selectedFilterIndex = 0;
  final List<String> _filters = ['ทั้งหมด', 'ไมโครเวฟ', 'หม้อไฟฟ้า'];
  final TextEditingController _searchController = TextEditingController();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// GET /api/favorites
  Future<void> _load() async {
    try {
      await FavoriteStore.load();
      _error = null;
    } catch (e) {
      _error = e is ApiException ? e.message : 'โหลดรายการบันทึกไม่สำเร็จ';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _s(Map<String, dynamic> r, String key) => (r[key] ?? '').toString();

  List<Map<String, dynamic>> _applyFilters(List<Map<String, dynamic>> all) {
    final query = _searchController.text.trim().toLowerCase();
    final filter = _filters[_selectedFilterIndex];

    return all.where((r) {
      final matchesSearch =
          query.isEmpty || _s(r, 'name').toLowerCase().contains(query);
      final matchesFilter =
          filter == 'ทั้งหมด' ||
          _s(r, 'category').contains(filter) ||
          _s(r, 'equipment').contains(filter);
      return matchesSearch && matchesFilter;
    }).toList();
  }

  Future<void> _removeRecipe(Map<String, dynamic> recipe) async {
    try {
      await FavoriteStore.remove(recipe);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e is ApiException ? e.message : 'นำออกไม่สำเร็จ')),
      );
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('นำ "${_s(recipe, 'name')}" ออกจากรายการบันทึกแล้ว'),
          duration: const Duration(seconds: 1),
        ),
      );
  }

  Future<void> _openRecipe(Map<String, dynamic> recipe) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RecipeDetailScreen(recipe: recipe),
      ),
    );
    // อาจถูกลบหรือแก้ไข → โหลดใหม่
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF7F2),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ValueListenableBuilder<List<Map<String, dynamic>>>(
          valueListenable: FavoriteStore.items,
          builder: (context, saved, _) {
            final recipes = _applyFilters(saved);

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'มื้อโปรดที่เก็บไว้',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${saved.length} สูตร • พร้อมทำเมื่อคุณหิว',
                    style: const TextStyle(fontSize: 13, color: Colors.black45),
                  ),
                  const SizedBox(height: 16),

                  // Search
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'ค้นหาเมนูหรือวัตถุดิบ',
                        hintStyle: TextStyle(
                          color: Colors.black38,
                          fontSize: 14,
                        ),
                        prefixIcon: Icon(Icons.search, color: Colors.black45),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Filter chips
                  SizedBox(
                    height: 36,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _filters.length,
                      itemBuilder: (context, index) {
                        final isSelected = _selectedFilterIndex == index;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: ChoiceChip(
                            label: Text(_filters[index]),
                            selected: isSelected,
                            onSelected: (_) =>
                                setState(() => _selectedFilterIndex = index),
                            selectedColor: const Color(0xFFD95328),
                            backgroundColor: const Color(0xFFEFE8DD),
                            labelStyle: TextStyle(
                              color: isSelected ? Colors.white : Colors.black87,
                              fontSize: 13,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            showCheckmark: false,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),

                  Expanded(
                    child: _loading && saved.isEmpty
                        ? const Center(
                            child: CircularProgressIndicator(color: Color(0xFFC65A2B)),
                          )
                        : _error != null && saved.isEmpty
                        ? Center(
                            child: Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 14, color: Colors.black38),
                            ),
                          )
                        : recipes.isEmpty
                        ? Center(
                            child: Text(
                              saved.isEmpty
                                  ? 'ยังไม่มีเมนูที่บันทึกไว้'
                                  : 'ไม่พบเมนูที่ตรงกับการค้นหา',
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.black38,
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: recipes.length,
                            itemBuilder: (context, index) =>
                                _buildRecipeCard(recipes[index]),
                          ),
                  ),

                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8.0),
                    child: Center(
                      child: Text(
                        'แตะสัญลักษณ์บันทึกอีกครั้งเพื่อนำออกจากรายการ',
                        style: TextStyle(fontSize: 11, color: Colors.black38),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: 1),
    );
  }

  Widget _buildRecipeCard(Map<String, dynamic> recipe) {
    final recipeName = _s(recipe, 'name');
    final tag = _s(recipe, 'category').isNotEmpty
        ? _s(recipe, 'category')
        : _s(recipe, 'equipment');

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: const Color(0xFFE5DDD3), width: 1.3),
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
                // รูปภาพด้านซ้าย
                Container(
                  width: 105,
                  height: 105,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0EAE1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: RecipeContent.hasImage(recipe)
                      ? RecipeContent.image(recipe)
                      : const Center(
                          child: Icon(
                            Icons.soup_kitchen,
                            size: 40,
                            color: Color(0xFFC7B198),
                          ),
                        ),
                ),
                const SizedBox(width: 14),

                // ข้อมูลเมนูด้านขวา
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
                          color: Color(0xFF302B27),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        '${_s(recipe, 'time')}  ·  ${_s(recipe, 'price')}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF81776D),
                        ),
                      ),
                      const SizedBox(height: 5),

                      // ชื่อผู้แต่ง และปุ่ม Bookmark
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _s(recipe, 'author').isNotEmpty
                                  ? _s(recipe, 'author')
                                  : 'ไม่ระบุผู้แต่ง',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF81776D),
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
                            onPressed: () => _removeRecipe(recipe),
                            icon: const Icon(
                              Icons.bookmark,
                              color: Color(0xFFC65A2B),
                              size: 21,
                            ),
                          ),
                        ],
                      ),

                      const Divider(height: 12, color: Color(0xFFE5DDD3)),

                      // เพิ่มปุ่มกดใจและคอมเมนต์เหมือนหน้า Home
                      RecipeSocialActions(
                        key: ValueKey('social-${recipe['id']}'),
                        recipeName: recipeName,
                        recipe: recipe,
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
}
