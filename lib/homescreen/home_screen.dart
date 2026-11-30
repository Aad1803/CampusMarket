import 'package:campusmarket/constant/const.dart';
import 'package:campusmarket/homescreen/product_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Colors
  static const Color themeColor = Color(0xFF2563EB);
  static const Color backgroundColor = Color(0xFFF7F8FA);
  static const Color whiteColor = Colors.white;
  static const Color primaryTextColor = Color(0xFF111827);
  static const Color secondaryTextColor = Color(0xFF6B7280);
  static const Color lightTextColor = Color(0xFF9CA3AF);
  static const Color borderColor = Color(0xFFE5E7EB);
  static const Color cardColor = Colors.white;

  final TextEditingController searchController = TextEditingController();

  int selectedCategory = 0;
  late final List<String> newCategories;

  List<Map<String, dynamic>> products = [];
  bool isLoading = true;

  // Active filter settings.
  String selectedCondition = 'All';
  String sortOption = 'Newest first';
  double? minimumPrice;
  double? maximumPrice;
  bool onlyWithImages = false;

  List<Map<String, dynamic>> get filteredProducts {
    final query = searchController.text.trim().toLowerCase();
    final selectedCategoryName =
        newCategories.isEmpty ? 'All' : newCategories[selectedCategory];

    final result = products.where((product) {
      final category = (product['category'] ?? '').toString();
      final condition = (product['condition'] ?? '').toString();
      final name = (product['name'] ?? product['productName'] ?? '').toString();
      final seller = (product['sellerName'] ?? '').toString();
      final description = (product['description'] ?? '').toString();

      if (selectedCategoryName != 'All' &&
          category.toLowerCase() != selectedCategoryName.toLowerCase()) {
        return false;
      }

      if (selectedCondition != 'All' &&
          condition.toLowerCase() != selectedCondition.toLowerCase()) {
        return false;
      }

      if (query.isNotEmpty &&
          !('$name $category $condition $seller $description')
              .toLowerCase()
              .contains(query)) {
        return false;
      }

      final price = _priceOf(product);
      if (minimumPrice != null && price < minimumPrice!) return false;
      if (maximumPrice != null && price > maximumPrice!) return false;

      if (onlyWithImages) {
        final images = product['images'];
        if (images is! List || images.isEmpty) return false;
      }

      return true;
    }).toList();

    switch (sortOption) {
      case 'Oldest first':
        result.sort((a, b) => _dateOf(a).compareTo(_dateOf(b)));
        break;
      case 'Price: low to high':
        result.sort((a, b) => _priceOf(a).compareTo(_priceOf(b)));
        break;
      case 'Price: high to low':
        result.sort((a, b) => _priceOf(b).compareTo(_priceOf(a)));
        break;
      case 'Name: A to Z':
        result.sort((a, b) => _productName(a)
            .toLowerCase()
            .compareTo(_productName(b).toLowerCase()));
        break;
      case 'Newest first':
      default:
        result.sort((a, b) => _dateOf(b).compareTo(_dateOf(a)));
    }

    return result;
  }

  String _productName(Map<String, dynamic> product) =>
      (product['name'] ?? product['productName'] ?? '').toString();

  double _priceOf(Map<String, dynamic> product) {
    final raw = product['price'];
    if (raw is num) return raw.toDouble();
    final cleaned = raw
            ?.toString()
            .replaceAll(',', '')
            .replaceAll(RegExp(r'[^0-9.]'), '') ??
        '';
    return double.tryParse(cleaned) ?? 0;
  }

  DateTime _dateOf(Map<String, dynamic> product) {
    final raw = product['createdAt'] ?? product['uploadedAt'];
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw != null) {
      final parsed = DateTime.tryParse(raw.toString());
      if (parsed != null) return parsed;
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  @override
  void initState() {
    super.initState();
    newCategories = List<String>.from(categories);
    if (!newCategories.contains('All')) {
      newCategories.insert(0, 'All');
    }
    fetchProducts();
  }

  Future<void> fetchProducts() async {
    try {
      final String currentUserId = user['userId'];

      final snapshot = await FirebaseFirestore.instance
          .collection('products')
          .where(
            'userId',
            isNotEqualTo: currentUserId,
          )
          .get();

      setState(() {
        products = snapshot.docs.map((doc) {
          return doc.data();
        }).toList();

        isLoading = false;
      });
    } catch (e) {
      print('Error: $e');

      setState(() {
        isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      // floatingActionButton: FloatingActionButton(
      //   onPressed: () {
      //     logoutUser();
      //   },
      // ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: _buildHeader(),
              ),
            ),

            // Search
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: _buildSearchBar(),
              ),
            ),

            // Categories title
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 28, 20, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Categories',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: primaryTextColor,
                      ),
                    ),
                    Text(
                      'See all',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: themeColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Categories
            SliverToBoxAdapter(
              child: SizedBox(
                height: 42,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: newCategories.length,
                  itemBuilder: (context, index) {
                    return _buildCategoryChip(index);
                  },
                ),
              ),
            ),

            // Filter options
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 25, 20, 15),
                child: _buildFilterSection(),
              ),
            ),

            // Product heading
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 5, 20, 15),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Recommended for you',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: primaryTextColor,
                      ),
                    ),
                    Text(
                      '${filteredProducts.length} items',
                      style: const TextStyle(
                        fontSize: 13,
                        color: secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Product grid / loading / empty state
            if (isLoading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (filteredProducts.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 30, 24, 50),
                  child: Column(
                    children: [
                      Icon(
                        Icons.search_off_rounded,
                        size: 52,
                        color: lightTextColor,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No items found',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: primaryTextColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Try another search or change your filters.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: secondaryTextColor),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () {
                          searchController.clear();
                          setState(() {
                            selectedCategory = 0;
                            selectedCondition = 'All';
                            minimumPrice = null;
                            maximumPrice = null;
                            onlyWithImages = false;
                            sortOption = 'Newest first';
                          });
                        },
                        child: const Text('Clear all filters'),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) =>
                        _buildProductCard(filteredProducts[index]),
                    childCount: filteredProducts.length,
                  ),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 0.65,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // HEADER
  // --------------------------------------------------

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
            height: 46,
            width: 46,
            decoration: BoxDecoration(
              color: whiteColor,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Image.asset('assets/logo.png')),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Find your perfect item ✨',
                style: TextStyle(
                  fontSize: 13,
                  color: secondaryTextColor,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Campus Marketplace',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: primaryTextColor,
                ),
              ),
            ],
          ),
        ),
        Container(
          height: 44,
          width: 44,
          decoration: BoxDecoration(
            color: whiteColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: borderColor,
            ),
          ),
          child: const Icon(
            Icons.notifications_none_rounded,
            color: primaryTextColor,
            size: 23,
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // SEARCH
  // --------------------------------------------------

  Widget _buildSearchBar() {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: lightThemeColor,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: borderColor),
      ),
      child: TextField(
        controller: searchController,
        onChanged: (_) => setState(() {}),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search products...',
          hintStyle: const TextStyle(
            color: lightTextColor,
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: secondaryTextColor,
            size: 23,
          ),
          suffixIcon: IconButton(
            tooltip: 'Open filters',
            onPressed: _showFilters,
            icon: const Icon(
              Icons.tune_rounded,
              color: themeColor,
              size: 21,
            ),
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // CATEGORY CHIP
  // --------------------------------------------------

  Widget _buildCategoryChip(int index) {
    final bool isSelected = selectedCategory == index;

    return GestureDetector(
      onTap: () {
        setState(() {
          selectedCategory = index;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(right: 9),
        padding: const EdgeInsets.symmetric(horizontal: 17),
        decoration: BoxDecoration(
          color: isSelected ? themeColor : lightThemeColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? themeColor : lightThemeColor,
          ),
        ),
        child: Center(
          child: Text(
            newCategories[index],
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isSelected ? whiteColor : secondaryTextColor,
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // FILTER SECTION
  // --------------------------------------------------

  Widget _buildFilterSection() {
    final activeCount = [
      selectedCondition != 'All',
      minimumPrice != null,
      maximumPrice != null,
      onlyWithImages,
      sortOption != 'Newest first',
    ].where((active) => active).length;

    return Row(
      children: [
        Expanded(
          flex: 12,
          child: _buildOptionButton(
            icon: Icons.tune_rounded,
            title: activeCount == 0 ? 'Filter' : 'Filter ($activeCount)',
            onTap: _showFilters,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 10,
          child: _buildOptionButton(
            icon: Icons.swap_vert_rounded,
            title: 'Sort',
            onTap: _showSortOptions,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 10,
          child: _buildOptionButton(
            icon: Icons.attach_money_rounded,
            title: 'Price',
            onTap: _showPriceFilter,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 9,
          child: _buildOptionButton(
            icon: Icons.auto_awesome_outlined,
            title: 'New',
            onTap: () {
              setState(() => sortOption = 'Newest first');
            },
          ),
        ),
      ],
    );
  }

  Widget _buildOptionButton({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Material(
      color: lightThemeColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: secondaryTextColor),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: secondaryTextColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showFilters() async {
    final minController = TextEditingController(
      text: minimumPrice?.toStringAsFixed(0) ?? '',
    );
    final maxController = TextEditingController(
      text: maximumPrice?.toStringAsFixed(0) ?? '',
    );

    String tempCondition = selectedCondition;
    bool tempOnlyWithImages = onlyWithImages;

    final conditionValues = products
        .map((p) => (p['condition'] ?? '').toString().trim())
        .where((value) => value.isNotEmpty && value.toLowerCase() != 'all')
        .toSet()
        .toList()
      ..sort();
    final availableConditions = <String>['All', ...conditionValues];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                20 + MediaQuery.of(context).viewInsets.bottom,
              ),
              decoration: const BoxDecoration(
                color: whiteColor,
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        height: 4,
                        width: 42,
                        decoration: BoxDecoration(
                          color: borderColor,
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Find your perfect item ✨',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: primaryTextColor,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setSheetState(() {
                              tempCondition = 'All';
                              tempOnlyWithImages = false;
                              minController.clear();
                              maxController.clear();
                            });
                          },
                          child: const Text('Reset'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Condition',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: primaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: availableConditions.map((condition) {
                        final selected = tempCondition == condition;
                        return ChoiceChip(
                          label: Text(condition),
                          selected: selected,
                          onSelected: (_) => setSheetState(
                            () => tempCondition = condition,
                          ),
                          selectedColor: themeColor.withOpacity(0.13),
                          labelStyle: TextStyle(
                            color: selected ? themeColor : secondaryTextColor,
                            fontWeight: FontWeight.w600,
                          ),
                          side: BorderSide(
                            color: selected ? themeColor : borderColor,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'Price range',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: primaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: minController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: _priceInputDecoration('Minimum (\$)'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: maxController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: _priceInputDecoration('Maximum (\$)'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: tempOnlyWithImages,
                      activeColor: themeColor,
                      title: const Text(
                        'Only show items with photos',
                        style: TextStyle(fontSize: 14),
                      ),
                      onChanged: (value) => setSheetState(
                        () => tempOnlyWithImages = value ?? false,
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: themeColor,
                          foregroundColor: whiteColor,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          final min = _parseOptionalPrice(minController.text);
                          final max = _parseOptionalPrice(maxController.text);

                          if ((minController.text.trim().isNotEmpty &&
                                  min == null) ||
                              (maxController.text.trim().isNotEmpty &&
                                  max == null)) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Enter a valid price.'),
                              ),
                            );
                            return;
                          }

                          if (min != null && max != null && min > max) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Minimum price cannot be greater than maximum price.',
                                ),
                              ),
                            );
                            return;
                          }

                          setState(() {
                            selectedCondition = tempCondition;
                            minimumPrice = min;
                            maximumPrice = max;
                            onlyWithImages = tempOnlyWithImages;
                          });
                          Navigator.pop(sheetContext);
                        },
                        child: const Text(
                          'Show matching items',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    minController.dispose();
    maxController.dispose();
  }

  InputDecoration _priceInputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: backgroundColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: borderColor),
      ),
    );
  }

  double? _parseOptionalPrice(String value) {
    final text = value.trim().replaceAll(',', '').replaceAll(r'$', '');
    if (text.isEmpty) return null;
    return double.tryParse(text);
  }

  Future<void> _showPriceFilter() async {
    final minController = TextEditingController(
      text: minimumPrice?.toStringAsFixed(0) ?? '',
    );
    final maxController = TextEditingController(
      text: maximumPrice?.toStringAsFixed(0) ?? '',
    );

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Filter by price'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: minController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: _priceInputDecoration('Minimum price (\$)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: maxController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: _priceInputDecoration('Maximum price (\$)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                minimumPrice = null;
                maximumPrice = null;
              });
              Navigator.pop(dialogContext);
            },
            child: const Text('Clear'),
          ),
          ElevatedButton(
            onPressed: () {
              final min = _parseOptionalPrice(minController.text);
              final max = _parseOptionalPrice(maxController.text);
              if ((minController.text.trim().isNotEmpty && min == null) ||
                  (maxController.text.trim().isNotEmpty && max == null)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Enter a valid price.')),
                );
                return;
              }
              if (min != null && max != null && min > max) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Minimum price cannot be greater than maximum price.',
                    ),
                  ),
                );
                return;
              }
              setState(() {
                minimumPrice = min;
                maximumPrice = max;
              });
              Navigator.pop(dialogContext);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );

    minController.dispose();
    maxController.dispose();
  }

  Future<void> _showSortOptions() async {
    const options = [
      'Newest first',
      'Oldest first',
      'Price: low to high',
      'Price: high to low',
      'Name: A to Z',
    ];

    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: whiteColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sort products',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: primaryTextColor,
                ),
              ),
              const SizedBox(height: 10),
              ...options.map(
                (option) => RadioListTile<String>(
                  value: option,
                  groupValue: sortOption,
                  activeColor: themeColor,
                  title: Text(option),
                  onChanged: (value) => Navigator.pop(context, value),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (chosen != null && mounted) {
      setState(() => sortOption = chosen);
    }
  }

  Widget _buildProductImage(Map<String, dynamic> product) {
    final images = product['images'];
    if (images is List && images.isNotEmpty && images.first != null) {
      try {
        final encoded = images.first.toString();
        final bytes = base64Decode(encoded.contains(',')
            ? encoded.substring(encoded.indexOf(',') + 1)
            : encoded);
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, __, ___) => _imagePlaceholder(),
        );
      } catch (_) {
        return _imagePlaceholder();
      }
    }
    return _imagePlaceholder();
  }

  Widget _imagePlaceholder() {
    return const Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        size: 40,
        color: lightTextColor,
      ),
    );
  }

  // --------------------------------------------------
  // PRODUCT CARD
  // --------------------------------------------------

  Widget _buildProductCard(Map<String, dynamic> product) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ProductDetailScreen(
              product: product,
            ),
          ),
        );
        // Product details screen will be added later.
      },
      child: Container(
        decoration: BoxDecoration(
          color: lightThemeColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: borderColor,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: Stack(
                children: [
                  Container(
                    color: lightThemeColor,
                    width: double.infinity,
                    height: double.infinity,
                    child: _buildProductImage(product),
                    // child: Image.network(
                    //   product['image'],
                    //   fit: BoxFit.cover,
                    //   errorBuilder: (context, error, stackTrace) {
                    //     return const Center(
                    //       child: Icon(
                    //         Icons.image_not_supported_outlined,
                    //         size: 40,
                    //         color: lightTextColor,
                    //       ),
                    //     );
                    //   },
                    // ),
                  ),

                  // Favorite
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      height: 34,
                      width: 34,
                      decoration: BoxDecoration(
                        color: whiteColor.withOpacity(0.92),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.favorite_border_rounded,
                        size: 18,
                        color: primaryTextColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Product information
            Expanded(
              flex: 5,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (product['name'] ??
                              product['productName'] ??
                              'Untitled item')
                          .toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: primaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      product['price'].toString(),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: themeColor,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            (product['condition'] ?? 'Condition not specified')
                                .toString(),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: secondaryTextColor,
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            '•',
                            style: TextStyle(
                              color: lightTextColor,
                            ),
                          ),
                        ),
                        Flexible(
                          child: Text(
                            (product['category'] ?? 'Other').toString(),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: secondaryTextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Container(
                          height: 22,
                          width: 22,
                          decoration: const BoxDecoration(
                            color: Color(0xFFE5E7EB),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.person,
                            size: 13,
                            color: secondaryTextColor,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            (product['sellerName'] ?? 'Campus seller')
                                .toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: secondaryTextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
