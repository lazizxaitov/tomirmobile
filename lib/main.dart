import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'dart:ui';

enum _ProfilePage {
  main,
  addresses,
  orders,
  bonuses,
  settings,
}

class UzbekPhoneMaskFormatter extends TextInputFormatter {
  const UzbekPhoneMaskFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final onlyDigits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    var local = '';
    if (onlyDigits.startsWith('998')) {
      local = onlyDigits.substring(3);
    } else if (onlyDigits.length <= 3) {
      local = '';
    } else if (onlyDigits.length <= 9) {
      local = onlyDigits;
    } else {
      // Keep only the local part when pasted/edited with extra prefix digits.
      local = onlyDigits.substring(onlyDigits.length - 9);
    }
    if (local.length > 9) local = local.substring(0, 9);

    final formatted = _formatLocal(local);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  String _formatLocal(String local) {
    final b = StringBuffer('+998');
    if (local.isEmpty) return b.toString();

    b.write(' ');
    if (local.length <= 2) {
      b.write(local);
      return b.toString();
    }
    b.write(local.substring(0, 2));

    if (local.length > 2) b.write(' ');
    if (local.length <= 5) {
      b.write(local.substring(2));
      return b.toString();
    }
    b.write(local.substring(2, 5));

    if (local.length > 5) b.write(' ');
    if (local.length <= 7) {
      b.write(local.substring(5));
      return b.toString();
    }
    b.write(local.substring(5, 7));

    if (local.length > 7) b.write(' ');
    b.write(local.substring(7));
    return b.toString();
  }
}

void main() {
  runApp(const TomirApp());
}

class TomirApp extends StatelessWidget {
  const TomirApp({super.key});

  @override
  Widget build(BuildContext context) {
    const brandRed = Color(0xFF8C0F16);
    const brandGreen = Color(0xFF6FB833);
    const cardWhite = Color(0xFFF7F3F1);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'TOMIR',
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.noScaling),
          child: child ?? const SizedBox.shrink(),
        );
      },
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: brandRed,
        colorScheme: const ColorScheme.light(
          primary: brandRed,
          secondary: brandGreen,
          surface: cardWhite,
          onSurface: Color(0xFF1A1A1A),
        ),
        textTheme: GoogleFonts.montserratTextTheme(
          ThemeData.light().textTheme,
        ).apply(
          bodyColor: Colors.white,
          displayColor: Colors.white,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  String? _selectedCategoryTitle;
  Map<String, String>? _selectedProduct;
  final PageController _detailController = PageController();
  late final PageController _bannerController;
  int _bannerIndex = 0;
  int _detailPage = 0;
  bool _isImageFullscreen = false;
  bool _showCart = false;
  bool _showAuth = false;
  bool _showRegister = false;
  bool _isAuthorized = false;
  String _userFullName = 'Пользователь';
  String _userPhone = '+998';
  _ProfilePage _profilePage = _ProfilePage.main;
  String _selectedLanguage = 'Русский';
  bool _authOpenedFromCheckout = false;
  bool _didPrecacheImages = false;
  String? _authError;
  bool _obscurePassword = true;
  bool _obscureRegisterPassword = true;
  final TextEditingController _phoneController =
      TextEditingController(text: '+998');
  final TextEditingController _passwordController = TextEditingController();
  static const _uzPhoneFormatter = UzbekPhoneMaskFormatter();
  final TextEditingController _registerNameController =
      TextEditingController();
  final TextEditingController _registerPhoneController =
      TextEditingController(text: '+998');
  final TextEditingController _registerPasswordController =
      TextEditingController();
  final List<Map<String, dynamic>> _cartItems = [];
  final List<String> _userAddresses = [
    'г. Ташкент, Юнусабад 12, дом 24',
    'г. Ташкент, Чиланзар 3, дом 17',
  ];

  void _safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  final _categories = const [
    {
      'title': '\u0425\u0438\u043c\u0438\u044f \u0434\u043b\u044f \u0434\u043e\u043c\u0430',
      'image':
          'https://picsum.photos/seed/tomir-cat-1/800/800',
    },
    {
      'title': '\u041f\u043e\u0441\u0443\u0434\u0430 \u0434\u043b\u044f \u043a\u0443\u0445\u043d\u0438',
      'image':
          'https://images.unsplash.com/photo-1523413651479-597eb2da0ad6?auto=format&fit=crop&w=800&q=80',
    },
    {
      'title': '\u0422\u043e\u0432\u0430\u0440\u044b \u0434\u043b\u044f \u0434\u0435\u0442\u0435\u0439',
      'image':
          'https://images.unsplash.com/photo-1516627145497-ae6968895b74?auto=format&fit=crop&w=800&q=80',
    },
    {
      'title': '\u0422\u043e\u0432\u0430\u0440\u044b \u0434\u043b\u044f \u0434\u043e\u043c\u0430',
      'image':
          'https://images.unsplash.com/photo-1501045661006-fcebe0257c3f?auto=format&fit=crop&w=800&q=80',
    },
  ];

  final _topProducts = const [
    {
      'title': '\u0428\u043e\u043a\u043e\u043b\u0430\u0434\u043d\u0438\u0446\u0430',
      'subtitle': '\u0412\u0430\u0437\u0430 \u0434\u043b\u044f \u0448\u043e\u043a\u043e\u043b\u0430\u0434\u043e\u0432 \u0437\u043e\u043b\u043e\u0442\u0438..',
      'price': '45.000 \u0441\u0443\u043c',
      'image':
          'https://picsum.photos/seed/tomir-prod-1/800/800',
    },
    {
      'title': '\u0413\u0435\u043b\u044c \u0434\u043b\u044f \u0441\u0442\u0438\u0440\u043a\u0438',
      'subtitle': '\u042d\u0444\u0444\u0435\u043a\u0442\u0438\u0432\u043d\u043e \u0443\u0434\u0430\u043b\u044f\u0435\u0442 \u0441\u0442\u043e\u0439\u043a..',
      'price': '55.000 \u0441\u0443\u043c',
      'image':
          'https://picsum.photos/seed/tomir-prod-2/800/800',
    },
    {
      'title': '\u041a\u043e\u043f\u0438\u043b\u043a\u0430 \u0434\u043b\u044f \u0434\u0435\u0442\u0435\u0439',
      'subtitle': '\u041a\u0440\u0443\u0442\u043e\u0439 \u043f\u043e\u0434\u0430\u0440\u043e\u043a \u0434\u043b\u044f \u0434\u0435\u0442\u0435\u0439..',
      'price': '35.000 \u0441\u0443\u043c',
      'image':
          'https://images.unsplash.com/photo-1509223197845-458d87318791?auto=format&fit=crop&w=800&q=80',
    },
    {
      'title': '\u0411\u043b\u0438\u043d\u043d\u0438\u0446\u0430',
      'subtitle': 'Anisa Pizza Pan \u0443\u0434\u043e\u0431\u043d\u0430 \u0431\u043b..',
      'price': '45.000 \u0441\u0443\u043c',
      'image':
          'https://images.unsplash.com/photo-1540189549336-e6e99c3679fe?auto=format&fit=crop&w=800&q=80',
    },
  ];

  final _deals = const [
    {
      'title': '\u0428\u043e\u043a\u043e\u043b\u0430\u0434\u043d\u0438\u0446\u0430',
      'subtitle': '\u0412\u0430\u0437\u0430 \u0434\u043b\u044f \u0448\u043e\u043a\u043e\u043b\u0430\u0434\u043e\u0432 \u0437\u043e\u043b\u043e\u0442\u0438..',
      'price': '35.000 \u0441\u0443\u043c',
      'image':
          'https://picsum.photos/seed/tomir-prod-1/800/800',
    },
    {
      'title': '\u0413\u0435\u043b\u044c \u0434\u043b\u044f \u0441\u0442\u0438\u0440\u043a\u0438',
      'subtitle': '\u042d\u0444\u0444\u0435\u043a\u0442\u0438\u0432\u043d\u043e \u0443\u0434\u0430\u043b\u044f\u0435\u0442 \u0441\u0442\u043e\u0439\u043a..',
      'price': '45.000 \u0441\u0443\u043c',
      'image':
          'https://picsum.photos/seed/tomir-prod-2/800/800',
    },
    {
      'title': '\u041a\u043e\u043f\u0438\u043b\u043a\u0430 \u0434\u043b\u044f \u0434\u0435\u0442\u0435\u0439',
      'subtitle': '\u041a\u0440\u0443\u0442\u043e\u0439 \u043f\u043e\u0434\u0430\u0440\u043e\u043a \u0434\u043b\u044f \u0434\u0435\u0442\u0435\u0439..',
      'price': '25.000 \u0441\u0443\u043c',
      'image':
          'https://images.unsplash.com/photo-1509223197845-458d87318791?auto=format&fit=crop&w=800&q=80',
    },
    {
      'title': '\u0411\u043b\u0438\u043d\u043d\u0438\u0446\u0430',
      'subtitle': 'Anisa Pizza Pan \u0443\u0434\u043e\u0431\u043d\u0430 \u0431\u043b..',
      'price': '35.000 \u0441\u0443\u043c',
      'image':
          'https://images.unsplash.com/photo-1540189549336-e6e99c3679fe?auto=format&fit=crop&w=800&q=80',
    },
  ];

  final List<String> _bannerImages = const [
    'https://picsum.photos/seed/tomir-banner-1/1200/700',
    'https://picsum.photos/seed/tomir-banner-2/1200/700',
    'https://picsum.photos/seed/tomir-banner-3/1200/700',
  ];

  @override
  void initState() {
    super.initState();
    _bannerController = PageController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didPrecacheImages) return;
    _didPrecacheImages = true;

    for (final url in _bannerImages.where((url) => url.isNotEmpty)) {
      precacheImage(
        NetworkImage(url),
        context,
        onError: (Object _, StackTrace? __) {},
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxWidth = MediaQuery.of(context).size.width;
    const designContentWidth = 393.0;
    final contentWidth = maxWidth < designContentWidth
        ? maxWidth
        : designContentWidth;
    Widget page = _buildTabsContent(contentWidth);

    if (_showRegister == true) {
      page = _buildRegisterContent(contentWidth);
    } else if (_showAuth == true) {
      page = _buildProfileLoginContent(contentWidth);
    }

    if (_showCart) {
      page = _buildCartContent(contentWidth);
    }

    if (_selectedProduct != null) {
      page = _buildProductDetail(_selectedProduct!);
      page = MediaQuery.removePadding(
        context: context,
        removeTop: true,
        child: page,
      );
    }

    return PopScope(
      canPop: !( (_showAuth == true) || (_showRegister == true) ),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_showAuth == true || _showRegister == true) {
          setState(() {
            _showAuth = false;
            _showRegister = false;
            _authOpenedFromCheckout = false;
            _authError = null;
          });
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF8C0F16),
        body: Stack(
          children: [
            SafeArea(child: page),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: (_selectedProduct == null &&
                    _showCart != true &&
                    _showAuth != true &&
                    _showRegister != true)
                ? SafeArea(
                    top: false,
                    child: _BottomNavBar(
                      selectedIndex: _selectedIndex,
                      onSelect: _onTabSelected,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return _TopBar(
      onCartTap: _openCart,
      hasCartItems: _cartItems.isNotEmpty,
    );
  }

  Widget _buildTabsContent(double contentWidth) {
    if (_selectedIndex == 0) {
      return _buildHomeContent(contentWidth);
    }
    if (_selectedIndex == 1) {
      return _selectedCategoryTitle == null
          ? _buildCategoriesContent(contentWidth)
          : _buildProductsContent(
              contentWidth,
              title: _selectedCategoryTitle!,
            );
    }
    return _buildProfilePlaceholder(contentWidth);
  }

  void _onTabSelected(int index) {
    if (_selectedIndex == index && !(index == 1 && _selectedCategoryTitle != null)) {
      return;
    }
    setState(() {
      final previousIndex = _selectedIndex;
      _selectedIndex = index;
      if (index == 1 && previousIndex != 1) {
        _selectedCategoryTitle = null;
      }
      if (index == 2 && previousIndex != 2) {
        _profilePage = _ProfilePage.main;
      }
      _showCart = false;
    });
  }

  Widget _buildHomeContent(double contentWidth) {
    const gap = 14.0;
    final innerWidth = (contentWidth - 32).clamp(0.0, double.infinity).toDouble();
    final safeListWidth = (innerWidth - gap * 2).clamp(0.0, double.infinity).toDouble();
    final categoryItemWidth = ((safeListWidth / 3) * 0.94).clamp(1.0, 10000.0).toDouble();
    final categoryScale = categoryItemWidth / 99;
    final categoryItemHeight = (114 * categoryScale * 1.02).clamp(1.0, 10000.0).toDouble();
    final productItemWidth = ((safeListWidth / 3) * 0.94).clamp(1.0, 10000.0).toDouble();
    final productScale = productItemWidth / 78;
    final productListHeight = (138 * productScale).clamp(1.0, 10000.0).toDouble();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTopBar(),
                    const SizedBox(height: 16),
                    _buildHeroBanner(),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        Expanded(
          child: RepaintBoundary(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(0, 0, 0, 140),
              child: Center(
                child: SizedBox(
                  width: contentWidth,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSectionHeader(
                          '\u041a\u0430\u0442\u0435\u0433\u043e\u0440\u0438\u0438',
                          onTap: () {
                            setState(() => _selectedCategoryTitle = null);
                            _onTabSelected(1);
                          },
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: categoryItemHeight,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _categories.length,
                            padding: const EdgeInsets.only(right: 24),
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: gap),
                            itemBuilder: (context, index) {
                              final item = _categories[index];
                              return SizedBox(
                                width: categoryItemWidth,
                                height: categoryItemHeight,
                                child: _CategoryCard(
                                  width: categoryItemWidth,
                                  title: item['title']!,
                                  imageUrl: item['image']!,
                                  onTap: () => _openCategory(item['title']!),
                                  cardHeightScale: 1.02,
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 28),
                        _buildSectionHeader(
                          '\u0422\u043e\u043f \u0442\u043e\u0432\u0430\u0440\u044b',
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: productListHeight,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _topProducts.length,
                            padding: const EdgeInsets.only(right: 24),
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: gap),
                            itemBuilder: (context, index) {
                              final item = _topProducts[index];
                              return _ProductCard(
                                width: productItemWidth,
                                title: item['title']!,
                                subtitle: item['subtitle']!,
                                price: item['price']!,
                                imageUrl: item['image']!,
                                onTap: () => _openProduct(item),
                                qty: _getCartQty(item['title']!),
                                onAddTap: () => _addToCart(item),
                                onIncreaseTap: () => _increaseProductQty(item),
                                onDecreaseTap: () => _decreaseProductQty(item),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 28),
                        _buildSectionHeader(
                          '\u0421\u043a\u0438\u0434\u043a\u0438 \u0438 \u0430\u043a\u0446\u0438\u0438',
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: productListHeight,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _deals.length,
                            padding: const EdgeInsets.only(right: 24),
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: gap),
                            itemBuilder: (context, index) {
                              final item = _deals[index];
                              return _ProductCard(
                                width: productItemWidth,
                                title: item['title']!,
                                subtitle: item['subtitle']!,
                                price: item['price']!,
                                imageUrl: item['image']!,
                                onTap: () => _openProduct(item),
                                qty: _getCartQty(item['title']!),
                                onAddTap: () => _addToCart(item),
                                onIncreaseTap: () => _increaseProductQty(item),
                                onDecreaseTap: () => _decreaseProductQty(item),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProductsContent(double contentWidth, {required String title}) {
    final width = (contentWidth - 32).clamp(0.0, double.infinity).toDouble();
    const crossAxisCount = 3;
    const gap = 14.0;
    final safeGridWidth = (width - gap * (crossAxisCount - 1))
        .clamp(0.0, double.infinity)
        .toDouble();
    final itemWidth = (safeGridWidth / crossAxisCount).clamp(1.0, 10000.0).toDouble();
    final items = List.generate(
      20,
      (index) => _topProducts[index % _topProducts.length],
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    _TopBarWithBack(
                      title: title,
                      onBack: () => setState(() => _selectedCategoryTitle = null),
                      onCartTap: _openCart,
                      hasCartItems: _cartItems.isNotEmpty,
                    ),
                    const SizedBox(height: 14),
                    const _SearchField(),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GridView.builder(
                  padding: const EdgeInsets.only(bottom: 140),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: gap,
                    mainAxisSpacing: 16,
                    childAspectRatio: itemWidth / (itemWidth * 1.77),
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return _ProductCard(
                      width: itemWidth,
                      title: item['title']!,
                      subtitle: item['subtitle']!,
                      price: item['price']!,
                      imageUrl: item['image']!,
                      onTap: () => _openProduct(item),
                      qty: _getCartQty(item['title']!),
                      onAddTap: () => _addToCart(item),
                      onIncreaseTap: () => _increaseProductQty(item),
                      onDecreaseTap: () => _decreaseProductQty(item),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoriesContent(double contentWidth) {
    final width = (contentWidth - 32).clamp(0.0, double.infinity).toDouble();
    const crossAxisCount = 3;
    const gap = 14.0;
    final safeGridWidth = (width - gap * (crossAxisCount - 1))
        .clamp(0.0, double.infinity)
        .toDouble();
    final itemWidth = (safeGridWidth / crossAxisCount).clamp(1.0, 10000.0).toDouble();
    final scale = itemWidth / 99;
    final itemHeight = (114 * scale).clamp(1.0, 10000.0).toDouble();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    _TopBarWithTitle(
                      title: '\u041a\u0430\u0442\u0435\u0433\u043e\u0440\u0438\u0438',
                      onCartTap: _openCart,
                      hasCartItems: _cartItems.isNotEmpty,
                    ),
                    const SizedBox(height: 14),
                    const _SearchField(),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GridView.builder(
                  padding: const EdgeInsets.only(bottom: 140),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: gap,
                    mainAxisSpacing: 16,
                    childAspectRatio: itemWidth / itemHeight,
                  ),
                  itemCount: _categories.length,
                  itemBuilder: (context, index) {
                    final item = _categories[index];
                    return _CategoryCard(
                      width: itemWidth,
                      title: item['title']!,
                      imageUrl: item['image']!,
                      onTap: () => _openCategory(item['title']!),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCartContent(double contentWidth) {
    final goodsTotal = _cartItems.fold<int>(
      0,
      (sum, item) => sum + ((item['price'] as int) * (item['qty'] as int)),
    );
    final delivery = goodsTotal > 0 ? 10000 : 0;
    final total = goodsTotal + delivery;
    final allSelected =
        _cartItems.isNotEmpty && _cartItems.every((e) => e['selected'] == true);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _CartTopBar(
                  title: '\u041a\u043e\u0440\u0437\u0438\u043d\u0430',
                  onBack: () {
                    setState(() => _showCart = false);
                  },
                  onClear: _removeSelectedCartItems,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    children: [
                      Expanded(
                        child: _cartItems.isEmpty
                            ? const Center(
                                child: Text(
                                  '\u041a\u043e\u0440\u0437\u0438\u043d\u0430 \u043f\u0443\u0441\u0442\u0430',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.only(bottom: 16),
                                itemCount: _cartItems.length,
                                separatorBuilder: (_, __) => Container(
                                  height: 1,
                                  margin: const EdgeInsets.symmetric(vertical: 12),
                                  color: Colors.white.withValues(alpha: 0.35),
                                ),
                                itemBuilder: (context, index) {
                                  final item = _cartItems[index];
                                  final selected = item['selected'] as bool;
                                  final qty = item['qty'] as int;
                                  final unitPrice = item['price'] as int;
                                  return Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      GestureDetector(
                                        onTap: () {
                                          setState(
                                            () => item['selected'] = !selected,
                                          );
                                        },
                                        child: Container(
                                          width: 26,
                                          height: 26,
                                          decoration: BoxDecoration(
                                            border: Border.all(
                                              color: Colors.white,
                                              width: 2,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: selected
                                              ? const Icon(
                                                  Icons.check,
                                                  color: Colors.white,
                                                  size: 16,
                                                )
                                              : null,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(16),
                                        child: (item['image'] as String).isEmpty
                                            ? Image.asset(
                                                'assets/icons/logo_v2.png',
                                                width: 72,
                                                height: 72,
                                                fit: BoxFit.contain,
                                              )
                                            : Image.network(
                                                item['image'] as String,
                                                width: 72,
                                                height: 72,
                                                fit: BoxFit.cover,
                                                errorBuilder:
                                                    (context, error, stack) =>
                                                        Image.asset(
                                                  'assets/icons/logo_v2.png',
                                                  width: 72,
                                                  height: 72,
                                                  fit: BoxFit.contain,
                                                ),
                                              ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item['title'] as String,
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              item['subtitle'] as String,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Colors.white70,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    _formatMoney(unitPrice * qty),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 14,
                                                      fontWeight: FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 36,
                                                  height: 36,
                                                  child: Material(
                                                    color: Colors.transparent,
                                                    child: InkWell(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        18,
                                                      ),
                                                      onTap: () {
                                                        if (qty > 1) {
                                                          setState(
                                                            () => item['qty'] =
                                                                qty - 1,
                                                          );
                                                        }
                                                      },
                                                      child: const Center(
                                                        child: Text(
                                                          '-',
                                                          style: TextStyle(
                                                            fontSize: 22,
                                                            height: 1,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  '$qty',
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                SizedBox(
                                                  width: 36,
                                                  height: 36,
                                                  child: Material(
                                                    color: Colors.transparent,
                                                    child: InkWell(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        18,
                                                      ),
                                                      onTap: () {
                                                        setState(
                                                          () =>
                                                              item['qty'] =
                                                                  qty + 1,
                                                        );
                                                      },
                                                      child: const Center(
                                                        child: Text(
                                                          '+',
                                                          style: TextStyle(
                                                            fontSize: 22,
                                                            height: 1,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          children: [
                            _CartTotalRow(
                              label: '\u0422\u043e\u0432\u0430\u0440\u044b',
                              value: _formatMoney(goodsTotal),
                            ),
                            const Divider(height: 18, color: Color(0xFFE8E1DE)),
                            _CartTotalRow(
                              label: '\u0414\u043e\u0441\u0442\u0430\u0432\u043a\u0430',
                              value: _formatMoney(delivery),
                            ),
                            const Divider(height: 22, color: Color(0xFFE8E1DE)),
                            _CartTotalRow(
                              label: '\u041e\u0431\u0449\u0430\u044f \u0441\u0443\u043c\u043c\u0430',
                              value: _formatMoney(total),
                              isBold: true,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                final next = !allSelected;
                                for (final item in _cartItems) {
                                  item['selected'] = next;
                                }
                              });
                            },
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.white, width: 2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: allSelected
                                  ? const Icon(
                                      Icons.check,
                                      color: Colors.white,
                                      size: 16,
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              '\u0412\u044b\u0431\u0440\u0430\u0442\u044c \u0432\u0441\u0451',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 14),
                            ),
                          ),
                          SizedBox(
                            height: 48,
                            child: ElevatedButton(
                              onPressed: _cartItems.isEmpty
                                  ? null
                                  : () {
                                      if (!_isAuthorized) {
                                        _showAuthRequiredDialog();
                                        return;
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF6FB833),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 24),
                              ),
                              child: const Text(
                                '\u041e\u043f\u043b\u0430\u0442\u0438\u0442\u044c',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _removeSelectedCartItems() {
    setState(() {
      _cartItems.removeWhere((item) => item['selected'] == true);
    });
  }

  String _formatMoney(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      buf.write(s[i]);
      final left = s.length - i - 1;
      if (left > 0 && left % 3 == 0) {
        buf.write(' ');
      }
    }
    return '${buf.toString()} \u0441\u0443\u043c';
  }

  int _parsePrice(String rawPrice) {
    final digitsOnly = rawPrice.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digitsOnly) ?? 0;
  }

  void _addToCart(Map<String, String> product) {
    _increaseProductQty(product);
  }

  int _getCartQty(String title) {
    final index = _cartItems.indexWhere((item) => item['title'] == title);
    if (index < 0) return 0;
    return _cartItems[index]['qty'] as int;
  }

  void _increaseProductQty(Map<String, String> product) {
    setState(() {
      final title = product['title'] ?? '';
      final existingIndex =
          _cartItems.indexWhere((item) => item['title'] == title);

      if (existingIndex >= 0) {
        final currentQty = _cartItems[existingIndex]['qty'] as int;
        _cartItems[existingIndex]['qty'] = currentQty + 1;
        _cartItems[existingIndex]['selected'] = true;
        return;
      }

      _cartItems.add({
        'title': title,
        'subtitle': _selectedCategoryTitle ?? '\u0422\u043e\u0432\u0430\u0440',
        'price': _parsePrice(product['price'] ?? '0'),
        'qty': 1,
        'selected': true,
        'image': product['image'] ?? '',
      });
    });
  }

  void _decreaseProductQty(Map<String, String> product) {
    setState(() {
      final title = product['title'] ?? '';
      final existingIndex =
          _cartItems.indexWhere((item) => item['title'] == title);
      if (existingIndex < 0) return;

      final currentQty = _cartItems[existingIndex]['qty'] as int;
      if (currentQty <= 1) {
        _cartItems.removeAt(existingIndex);
      } else {
        _cartItems[existingIndex]['qty'] = currentQty - 1;
      }
    });
  }

  void _openCategory(String title) {
    setState(() {
      _selectedIndex = 1;
      _selectedCategoryTitle = title;
      _showCart = false;
      _showAuth = false;
      _showRegister = false;
    });
  }

  void _openProduct(Map<String, String> product) {
    setState(() {
      _selectedProduct = product;
      _detailPage = 0;
      _isImageFullscreen = false;
      _showCart = false;
      _showAuth = false;
      _showRegister = false;
    });
  }

  void _openCart() {
    setState(() {
      _showCart = true;
      _showAuth = false;
      _showRegister = false;
      _selectedProduct = null;
    });
  }

  void _openAuthForCheckout() {
    setState(() {
      _showAuth = true;
      _showRegister = false;
      _showCart = false;
      _selectedProduct = null;
      _authOpenedFromCheckout = true;
      _authError = null;
    });
  }

  void _openRegisterForCheckout() {
    setState(() {
      _showRegister = true;
      _showAuth = false;
      _showCart = false;
      _selectedProduct = null;
      _authOpenedFromCheckout = true;
      _authError = null;
    });
  }

  void _openLoginFromRegister() {
    setState(() {
      _showAuth = true;
      _showRegister = false;
      _authError = null;
    });
  }

  Future<void> _showAuthRequiredDialog({bool startWithRegister = false}) async {
    bool isRegisterModal = startWithRegister;
    bool localObscureLogin = true;
    bool localObscureRegister = true;
    String? localError;

    Future<void> submitLoginFromModal(
      BuildContext dialogContext,
      void Function(void Function()) setDialogState,
    ) async {
      final phone = _phoneController.text.trim();
      final password = _passwordController.text;

      if (!_isValidPhone(phone)) {
        setDialogState(() => localError = 'Проверьте номер телефона');
        return;
      }
      if (password.length < 6) {
        setDialogState(
          () => localError = 'Пароль должен быть не менее 6 символов',
        );
        return;
      }

      if (!mounted) return;
      setState(() {
        _isAuthorized = true;
        _userPhone = phone;
        _authOpenedFromCheckout = false;
        _authError = null;
      });
      _passwordController.clear();
      Navigator.of(dialogContext).pop();
    }

    Future<void> submitRegisterFromModal(
      BuildContext dialogContext,
      void Function(void Function()) setDialogState,
    ) async {
      final fullName = _registerNameController.text.trim();
      final phone = _registerPhoneController.text.trim();
      final password = _registerPasswordController.text;

      if (fullName.isEmpty) {
        setDialogState(() => localError = 'Введите имя и фамилию');
        return;
      }
      if (!_isValidPhone(phone)) {
        setDialogState(() => localError = 'Проверьте номер телефона');
        return;
      }
      if (password.length < 6) {
        setDialogState(
          () => localError = 'Пароль должен быть не менее 6 символов',
        );
        return;
      }

      if (!mounted) return;
      setState(() {
        _isAuthorized = true;
        _userFullName = fullName;
        _userPhone = phone;
        _authOpenedFromCheckout = false;
        _authError = null;
      });
      _registerPasswordController.clear();
      Navigator.of(dialogContext).pop();
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.18),
      builder: (dialogContext) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
          child: Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 18),
            child: StatefulBuilder(
              builder: (context, setDialogState) {
                final baseModalHeight = isRegisterModal ? 374.0 : 304.0;
                final modalHeight = baseModalHeight + (localError != null ? 30.0 : 0.0);
                return Container(
                  height: modalHeight,
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 22),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F3F1).withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 24,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Добро пожаловать',
                        style: TextStyle(
                          color: Color(0xFF8C0F16),
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (!isRegisterModal) ...[
                        const SizedBox(height: 6),
                        const Text(
                          'Войдите в свой аккаунт',
                          style: TextStyle(
                            color: Color(0xFF8C0F16),
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 24),
                      ] else ...[
                        const SizedBox(height: 18),
                      ],
                      if (isRegisterModal) ...[
                        const SizedBox(height: 6),
                        Container(
                          height: 55,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: const Color(0xFF8C0F16),
                              width: 1.6,
                            ),
                          ),
                          child: Center(
                            child: TextField(
                              controller: _registerNameController,
                              minLines: 1,
                              maxLines: 1,
                              style: const TextStyle(
                                color: Color(0xFF8C0F16),
                                fontSize: 18,
                              ),
                              decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                                hintText: 'Имя Фамилия',
                                hintStyle: TextStyle(
                                  color: Color(0xFF8C0F16),
                                  fontSize: 18,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      Container(
                        height: 55,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: const Color(0xFF8C0F16),
                            width: 1.6,
                          ),
                        ),
                        child: Center(
                          child: TextField(
                            controller: isRegisterModal
                                ? _registerPhoneController
                                : _phoneController,
                            keyboardType: TextInputType.phone,
                            inputFormatters: const [_uzPhoneFormatter],
                            minLines: 1,
                            maxLines: 1,
                            style: const TextStyle(
                              color: Color(0xFF8C0F16),
                              fontSize: 18,
                            ),
                            decoration: const InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 55,
                              padding: const EdgeInsets.symmetric(horizontal: 18),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: const Color(0xFF8C0F16),
                                  width: 1.6,
                                ),
                              ),
                              child: Center(
                                child: TextField(
                                  controller: isRegisterModal
                                      ? _registerPasswordController
                                      : _passwordController,
                                  obscureText: isRegisterModal
                                      ? localObscureRegister == true
                                      : localObscureLogin == true,
                                  onSubmitted: (_) => isRegisterModal
                                      ? submitRegisterFromModal(
                                          dialogContext,
                                          setDialogState,
                                        )
                                      : submitLoginFromModal(
                                          dialogContext,
                                          setDialogState,
                                        ),
                                  minLines: 1,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    color: Color(0xFF8C0F16),
                                    fontSize: 18,
                                  ),
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    border: InputBorder.none,
                                    contentPadding: EdgeInsets.zero,
                                    hintText: 'Пароль',
                                    hintStyle: TextStyle(
                                      color: Color(0xFF8C0F16),
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 74,
                            height: 55,
                            child: ElevatedButton(
                              onPressed: () => isRegisterModal
                                  ? submitRegisterFromModal(
                                      dialogContext,
                                      setDialogState,
                                    )
                                  : submitLoginFromModal(
                                      dialogContext,
                                      setDialogState,
                                    ),
                              style: ElevatedButton.styleFrom(
                                elevation: 0,
                                backgroundColor: const Color(0xFF6FB833),
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 55),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                visualDensity: VisualDensity.compact,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(22),
                                ),
                              ),
                              child: const Icon(
                                Icons.chevron_right_rounded,
                                size: 42,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (localError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          localError!,
                          style: const TextStyle(
                            color: Color(0xFF8C0F16),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      SizedBox(height: isRegisterModal ? 22 : 14),
                      if (isRegisterModal)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Уже есть аккаунт?',
                              style: TextStyle(
                                color: Color(0xFF8C0F16),
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => setDialogState(() {
                                isRegisterModal = false;
                                localError = null;
                              }),
                              child: const Text(
                                'Войти',
                                style: TextStyle(
                                  color: Color(0xFF8C0F16),
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        Center(
                          child: TextButton(
                            onPressed: () => setDialogState(() {
                              isRegisterModal = true;
                              localError = null;
                            }),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF8C0F16),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                            ),
                            child: const Text(
                              'Создать аккаунт',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  bool _isValidPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.startsWith('998') && digits.length == 12;
  }

  void _submitLogin() {
    final phone = _phoneController.text.trim();
    final password = _passwordController.text;

    if (!_isValidPhone(phone)) {
      setState(() {
        _authError = '\u041f\u0440\u043e\u0432\u0435\u0440\u044c\u0442\u0435 \u043d\u043e\u043c\u0435\u0440 \u0442\u0435\u043b\u0435\u0444\u043e\u043d\u0430';
      });
      return;
    }
    if (password.length < 6) {
      setState(() {
        _authError =
            '\u041f\u0430\u0440\u043e\u043b\u044c \u0434\u043e\u043b\u0436\u0435\u043d \u0431\u044b\u0442\u044c \u043d\u0435 \u043c\u0435\u043d\u0435\u0435 6 \u0441\u0438\u043c\u0432\u043e\u043b\u043e\u0432';
      });
      return;
    }

    setState(() {
      _isAuthorized = true;
      _userPhone = phone;
      _showAuth = false;
      _showCart = _authOpenedFromCheckout;
      _authOpenedFromCheckout = false;
      _authError = null;
      _obscurePassword = true;
      _passwordController.clear();
    });
  }

  void _submitRegister() {
    final fullName = _registerNameController.text.trim();
    final phone = _registerPhoneController.text.trim();
    final password = _registerPasswordController.text;

    if (fullName.isEmpty) {
      setState(() {
        _authError = 'Введите имя и фамилию';
      });
      return;
    }
    if (!_isValidPhone(phone)) {
      setState(() {
        _authError = 'Проверьте номер телефона';
      });
      return;
    }
    if (password.length < 6) {
      setState(() {
        _authError = 'Пароль должен быть не менее 6 символов';
      });
      return;
    }

    setState(() {
      _isAuthorized = true;
      _userFullName = fullName;
      _userPhone = phone;
      _showRegister = false;
      _showCart = _authOpenedFromCheckout;
      _authOpenedFromCheckout = false;
      _authError = null;
      _obscureRegisterPassword = true;
      _registerPasswordController.clear();
    });
  }

  void _logoutAccount() {
    setState(() {
      _isAuthorized = false;
      _showAuth = false;
      _showRegister = false;
      _authError = null;
      _passwordController.clear();
      _registerPasswordController.clear();
    });
  }

  void _deleteAccount() {
    setState(() {
      _isAuthorized = false;
      _userFullName = 'Пользователь';
      _userPhone = '+998';
      _showAuth = false;
      _showRegister = false;
      _authError = null;
      _passwordController.clear();
      _registerNameController.clear();
      _registerPhoneController.text = '+998';
      _registerPasswordController.clear();
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    _registerNameController.dispose();
    _registerPhoneController.dispose();
    _registerPasswordController.dispose();
    _bannerController.dispose();
    _detailController.dispose();
    super.dispose();
  }

  Widget _buildProductDetail(Map<String, String> product) {
    final size = MediaQuery.of(context).size;
    final modalHeight = size.height * 0.4;
    const imageOverlap = 20.0;
    final imageAreaHeight = size.height - modalHeight + imageOverlap;
    final contentWidth = (size.width.clamp(300.0, 384.0).toDouble() + 32)
        .clamp(0, size.width)
        .toDouble();
    final images = List<String>.generate(
      3,
      (_) => product['image'] ?? '',
    );
    final detailQty = _getCartQty(product['title'] ?? '');

    return Stack(
      children: [
        if (_isImageFullscreen)
          Positioned.fill(
            child: GestureDetector(
              onTap: () => _safeSetState(() {
                _isImageFullscreen = false;
              }),
              child: PageView.builder(
                controller: _detailController,
                onPageChanged: (index) =>
                    _safeSetState(() => _detailPage = index),
                itemCount: images.length,
                itemBuilder: (context, index) {
                  final url = images[index];
                  return url.isEmpty
                      ? Center(
                          child: Image.asset(
                            'assets/icons/logo_v2.png',
                            fit: BoxFit.contain,
                          ),
                        )
                      : Image.network(
                          url,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stack) => Center(
                            child: Image.asset(
                              'assets/icons/logo_v2.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                        );
                },
              ),
            ),
          )
        else
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: imageAreaHeight,
            child: GestureDetector(
              onTap: () => _safeSetState(() {
                _isImageFullscreen = true;
              }),
              child: PageView.builder(
                controller: _detailController,
                onPageChanged: (index) =>
                    _safeSetState(() => _detailPage = index),
                itemCount: images.length,
                itemBuilder: (context, index) {
                  final url = images[index];
                  return url.isEmpty
                      ? Center(
                          child: Image.asset(
                            'assets/icons/logo_v2.png',
                            fit: BoxFit.contain,
                          ),
                        )
                      : Image.network(
                          url,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stack) => Center(
                            child: Image.asset(
                              'assets/icons/logo_v2.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                        );
                },
              ),
            ),
          ),
        if (!_isImageFullscreen)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              clipBehavior: Clip.antiAlias,
              child: Container(
                height: modalHeight,
                color: const Color(0xFF8C0F16),
                padding: const EdgeInsets.only(top: 16, bottom: 24),
                child: SafeArea(
                  top: false,
                  child: Center(
                    child: SizedBox(
                      width: contentWidth,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                SizedBox(
                                  width: 46,
                                  height: 46,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.2),
                                      shape: BoxShape.circle,
                                    ),
                                    child: IconButton(
                                      icon: const Icon(
                                        Icons.arrow_back_ios_new_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        setState(() => _selectedProduct = null);
                                      },
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: List.generate(
                                      images.length,
                                      (index) {
                                        final isActive = index == _detailPage;
                                        return Container(
                                          width: isActive ? 14 : 6,
                                          height: 6,
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isActive
                                                ? Colors.white
                                                : Colors.white.withValues(alpha: 0.5),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 46,
                                  height: 46,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.2),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.play_arrow_rounded,
                                      color: Colors.white,
                                      size: 22,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Text(
                              product['title'] ?? '',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _selectedCategoryTitle ??
                                  '\u041a\u0430\u0442\u0435\u0433\u043e\u0440\u0438\u044f \u0442\u043e\u0432\u0430\u0440\u0430',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white70,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Expanded(
                              child: SingleChildScrollView(
                                child: Text(
                                  '\u0421\u0435\u0439\u0444-\u043a\u043e\u043f\u0438\u043b\u043a\u0430 \u2014 '
                                  '\u043e\u0442\u043b\u0438\u0447\u043d\u044b\u0439 \u043f\u043e\u0434\u0430\u0440\u043e\u043a '
                                  '\u0434\u043b\u044f \u0434\u0435\u0442\u0435\u0439. '
                                  '\u041f\u043e\u043c\u043e\u0433\u0430\u0435\u0442 \u0443\u0447\u0438\u0442\u044c\u0441\u044f '
                                  '\u043a\u043e\u043f\u0438\u0442\u044c \u0438 \u0431\u0435\u0440\u0435\u0447\u044c '
                                  '\u0434\u0435\u043d\u044c\u0433\u0438.',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.4,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.center,
                              child: SizedBox(
                                width: contentWidth * 0.85,
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 320),
                                  switchInCurve: Curves.easeOutCubic,
                                  switchOutCurve: Curves.easeInCubic,
                                  transitionBuilder: (child, animation) {
                                    return FadeTransition(
                                      opacity: animation,
                                      child: SizeTransition(
                                        sizeFactor: animation,
                                        axisAlignment: -1,
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: detailQty == 0
                                      ? Row(
                                          key: const ValueKey('detail_add'),
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  '\u0426\u0435\u043d\u0430:',
                                                  style: TextStyle(
                                                    color: Colors.white70,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  product['price'] ?? '',
                                                  style: const TextStyle(
                                                    fontSize: 22,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            SizedBox(
                                              height: 50,
                                              child: ElevatedButton.icon(
                                                onPressed: () =>
                                                    _addToCart(product),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      const Color(0xFF6FB833),
                                                  foregroundColor: Colors.white,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(12),
                                                  ),
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 20,
                                                  ),
                                                ),
                                                icon: const Icon(
                                                  Icons.shopping_bag_outlined,
                                                  size: 16,
                                                ),
                                                label: const Text(
                                                  '\u0414\u043e\u0431\u0430\u0432\u0438\u0442\u044c',
                                                ),
                                              ),
                                            ),
                                          ],
                                        )
                                      : Column(
                                          key: const ValueKey('detail_qty'),
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              '\u0426\u0435\u043d\u0430:',
                                              style: TextStyle(
                                                color: Colors.white70,
                                                fontSize: 12,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              product['price'] ?? '',
                                              style: const TextStyle(
                                                fontSize: 22,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            SizedBox(
                                              width: double.infinity,
                                              height: 50,
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF6FB833),
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                ),
                                                child: Row(
                                                  children: [
                                                    IconButton(
                                                      onPressed: () =>
                                                          _decreaseProductQty(
                                                        product,
                                                      ),
                                                      icon: const Icon(
                                                        Icons.remove,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                    Expanded(
                                                      child: Center(
                                                        child: Text(
                                                          '$detailQty',
                                                          style: const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 18,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    IconButton(
                                                      onPressed: () =>
                                                          _increaseProductQty(
                                                        product,
                                                      ),
                                                      icon: const Icon(
                                                        Icons.add,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildProfileLoginContent(double contentWidth) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(0, 20, 0, 140),
      child: Center(
        child: SizedBox(
          width: contentWidth,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 46,
                    height: 46,
                    child: IconButton(
                      onPressed: () => setState(() {
                        _showAuth = false;
                        _authOpenedFromCheckout = false;
                        _authError = null;
                      }),
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Image.asset(
                  'assets/icons/logo_v2.png',
                  width: 92,
                  height: 92,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 14),
                Image.asset(
                  'assets/icons/logo_v3.png',
                  width: 220,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 80),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(26, 28, 26, 26),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F3F1),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '\u0414\u043e\u0431\u0440\u043e \u043f\u043e\u0436\u0430\u043b\u043e\u0432\u0430\u0442\u044c',
                        style: TextStyle(
                          color: Color(0xFF8C0F16),
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        '\u0412\u043e\u0439\u0434\u0438\u0442\u0435 \u0432 \u0441\u0432\u043e\u0439 \u0430\u043a\u043a\u0430\u0443\u043d\u0442',
                        style: TextStyle(
                          color: Color(0xFF8C0F16),
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 55,
                              padding: const EdgeInsets.symmetric(horizontal: 18),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: const Color(0xFF8C0F16),
                                  width: 1.6,
                                ),
                              ),
                              child: Center(
                                child: Transform.translate(
                                  offset: const Offset(0, 0),
                                  child: TextField(
                                    controller: _phoneController,
                                    keyboardType: TextInputType.phone,
                            inputFormatters: const [_uzPhoneFormatter],
                                    minLines: 1,
                                    maxLines: 1,
                                    style: const TextStyle(
                                      color: Color(0xFF8C0F16),
                                      fontSize: 22,
                                      height: 1.0,
                                    ),
                                    strutStyle: const StrutStyle(
                                      fontSize: 22,
                                      height: 1.0,
                                      forceStrutHeight: true,
                                    ),
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      border: InputBorder.none,
                                      contentPadding: EdgeInsets.symmetric(
                                        vertical: 0,
                                        horizontal: 0,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 74,
                            height: 55,
                            child: ElevatedButton(
                              onPressed: _submitLogin,
                              style: ElevatedButton.styleFrom(
                                elevation: 0,
                                backgroundColor: const Color(0xFF6FB833),
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 55),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                visualDensity: VisualDensity.compact,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(22),
                                ),
                              ),
                              child: const Icon(
                                Icons.chevron_right_rounded,
                                size: 42,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        height: 55,
                        padding: const EdgeInsets.only(left: 18, right: 6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: const Color(0xFF8C0F16),
                            width: 1.6,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Center(
                                child: Transform.translate(
                                  offset: const Offset(0, 0),
                                  child: TextField(
                                    controller: _passwordController,
                                    obscureText: _obscurePassword == true,
                                    onSubmitted: (_) => _submitLogin(),
                                    minLines: 1,
                                    maxLines: 1,
                                    style: const TextStyle(
                                      color: Color(0xFF8C0F16),
                                      fontSize: 22,
                                      height: 1.0,
                                    ),
                                    strutStyle: const StrutStyle(
                                      fontSize: 22,
                                      height: 1.0,
                                      forceStrutHeight: true,
                                    ),
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      border: InputBorder.none,
                                      contentPadding: EdgeInsets.symmetric(
                                        vertical: 0,
                                        horizontal: 0,
                                      ),
                                      hintText: '\u041f\u0430\u0440\u043e\u043b\u044c',
                                      hintStyle: TextStyle(
                                        color: Color(0xFF8C0F16),
                                        fontSize: 22,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !(_obscurePassword == true),
                              ),
                              icon: Icon(
                                _obscurePassword == true
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: const Color(0xFF8C0F16),
                                size: 34,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_authError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _authError!,
                          style: const TextStyle(
                            color: Color(0xFF8C0F16),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '\u0417\u0430\u0431\u044b\u043b \u043f\u0430\u0440\u043e\u043b\u044c ?',
                            style: TextStyle(
                              color: Color(0xFF8C0F16),
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          GestureDetector(
                            onTap: _openRegisterForCheckout,
                            child: const Text(
                              '\u0421\u043e\u0437\u0434\u0430\u0442\u044c \u0430\u043a\u043a\u0430\u0443\u043d\u0442',
                              style: TextStyle(
                                color: Color(0xFF8C0F16),
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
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

  Widget _buildRegisterContent(double contentWidth) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(0, 20, 0, 140),
      child: Center(
        child: SizedBox(
          width: contentWidth,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 46,
                    height: 46,
                    child: IconButton(
                      onPressed: () => setState(() {
                        _showRegister = false;
                        _authOpenedFromCheckout = false;
                        _authError = null;
                      }),
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Image.asset(
                  'assets/icons/logo_v2.png',
                  width: 92,
                  height: 92,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 14),
                Image.asset(
                  'assets/icons/logo_v3.png',
                  width: 220,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 80),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(26, 28, 26, 26),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F3F1),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Добро пожаловать',
                        style: TextStyle(
                          color: Color(0xFF8C0F16),
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Создайте аккаунт в приложении Tomir',
                        style: TextStyle(
                          color: Color(0xFF8C0F16),
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        height: 55,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: const Color(0xFF8C0F16),
                            width: 1.6,
                          ),
                        ),
                        child: Center(
                          child: TextField(
                            controller: _registerNameController,
                            minLines: 1,
                            maxLines: 1,
                            style: const TextStyle(
                              color: Color(0xFF8C0F16),
                              fontSize: 22,
                            ),
                            decoration: const InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              hintText: 'Имя Фамилия',
                              hintStyle: TextStyle(
                                color: Color(0xFF8C0F16),
                                fontSize: 22,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        height: 55,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: const Color(0xFF8C0F16),
                            width: 1.6,
                          ),
                        ),
                        child: Center(
                          child: TextField(
                            controller: _registerPhoneController,
                            keyboardType: TextInputType.phone,
                            inputFormatters: const [_uzPhoneFormatter],
                            minLines: 1,
                            maxLines: 1,
                            style: const TextStyle(
                              color: Color(0xFF8C0F16),
                              fontSize: 22,
                            ),
                            decoration: const InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 55,
                              padding: const EdgeInsets.only(left: 18, right: 6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: const Color(0xFF8C0F16),
                                  width: 1.6,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _registerPasswordController,
                                      obscureText:
                                          _obscureRegisterPassword == true,
                                      onSubmitted: (_) => _submitRegister(),
                                      minLines: 1,
                                      maxLines: 1,
                                      style: const TextStyle(
                                        color: Color(0xFF8C0F16),
                                        fontSize: 22,
                                      ),
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        border: InputBorder.none,
                                        contentPadding: EdgeInsets.zero,
                                        hintText: 'Пароль',
                                        hintStyle: TextStyle(
                                          color: Color(0xFF8C0F16),
                                          fontSize: 22,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 74,
                            height: 55,
                            child: ElevatedButton(
                              onPressed: _submitRegister,
                              style: ElevatedButton.styleFrom(
                                elevation: 0,
                                backgroundColor: const Color(0xFF6FB833),
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 55),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                visualDensity: VisualDensity.compact,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(22),
                                ),
                              ),
                              child: const Icon(
                                Icons.chevron_right_rounded,
                                size: 42,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_authError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _authError!,
                          style: const TextStyle(
                            color: Color(0xFF8C0F16),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Уже есть аккаунт?',
                            style: TextStyle(
                              color: Color(0xFF8C0F16),
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          GestureDetector(
                            onTap: _openLoginFromRegister,
                            child: const Text(
                              'Войти',
                              style: TextStyle(
                                color: Color(0xFF8C0F16),
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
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

  Widget _buildProfilePlaceholder(double contentWidth) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _profilePage == _ProfilePage.main
                    ? _TopBarWithTitle(
                        title: '???????',
                        onCartTap: _openCart,
                        hasCartItems: _cartItems.isNotEmpty,
                      )
                    : _TopBarWithBack(
                        title: _profilePageTitle(),
                        onBack: () => setState(() => _profilePage = _ProfilePage.main),
                        onCartTap: _openCart,
                        hasCartItems: _cartItems.isNotEmpty,
                      ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: !_isAuthorized
              ? Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: contentWidth,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: SizedBox(
                        width: double.infinity,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '?? ???????? ????',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                '??????? ??? ?????????????????, ????? ??????????.',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                height: 46,
                                child: ElevatedButton(
                                  onPressed: _showAuthRequiredDialog,
                                  style: ElevatedButton.styleFrom(
                                    elevation: 0,
                                    backgroundColor: const Color(0xFF6FB833),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text(
                                    '?????',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                height: 46,
                                child: OutlinedButton(
                                  onPressed: () => _showAuthRequiredDialog(
                                    startWithRegister: true,
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(color: Colors.white),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text(
                                    '??????????????????',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: contentWidth,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 140),
                      child: _buildAuthorizedProfileContent(),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  String _profilePageTitle() {
    switch (_profilePage) {
      case _ProfilePage.addresses:
        return '??? ??????';
      case _ProfilePage.orders:
        return '??? ??????';
      case _ProfilePage.bonuses:
        return '??? ??????';
      case _ProfilePage.settings:
        return '?????????';
      case _ProfilePage.main:
        return '???????';
    }
  }

  Widget _buildAuthorizedProfileContent() {
    switch (_profilePage) {
      case _ProfilePage.addresses:
        return _buildAddressesPage();
      case _ProfilePage.orders:
        return _buildOrdersPage();
      case _ProfilePage.bonuses:
        return _buildBonusesPage();
      case _ProfilePage.settings:
        return _buildSettingsPage();
      case _ProfilePage.main:
        return _buildProfileMainPage();
    }
  }

  Widget _buildProfileMainPage() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F3F1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFF6FB833).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.person_rounded,
                  color: Color(0xFF8C0F16),
                  size: 30,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _userFullName.isEmpty ? '????????????' : _userFullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF8C0F16),
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _userPhone,
                      style: const TextStyle(
                        color: Color(0xFF8C0F16),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _ProfileMenuRow(
          icon: Icons.location_on_outlined,
          title: '??? ??????',
          onTap: () => setState(() => _profilePage = _ProfilePage.addresses),
        ),
        const SizedBox(height: 8),
        _ProfileMenuRow(
          icon: Icons.receipt_long_outlined,
          title: '??? ??????',
          onTap: () => setState(() => _profilePage = _ProfilePage.orders),
        ),
        const SizedBox(height: 8),
        _ProfileMenuRow(
          icon: Icons.stars_outlined,
          title: '??? ??????',
          onTap: () => setState(() => _profilePage = _ProfilePage.bonuses),
        ),
        const SizedBox(height: 8),
        _ProfileMenuRow(
          icon: Icons.settings_outlined,
          title: '?????????',
          onTap: () => setState(() => _profilePage = _ProfilePage.settings),
        ),
        const SizedBox(height: 8),
        _ProfileMenuRow(
          icon: Icons.lock_outline_rounded,
          title: '???????? ??????',
          onTap: _showChangePasswordDialog,
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton.icon(
            onPressed: _confirmLogout,
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text(
              '????? ?? ????????',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              elevation: 0,
              backgroundColor: const Color(0xFF6FB833),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: OutlinedButton.icon(
            onPressed: _confirmDeleteAccount,
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text(
              '??????? ???????',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFF8C0F16)),
              foregroundColor: const Color(0xFF8C0F16),
              backgroundColor: const Color(0xFFF7F3F1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAddressesPage() {
    return Column(
      children: [
        ..._userAddresses.map(
          (address) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _ProfileMenuRow(
              icon: Icons.location_on_outlined,
              title: address,
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.add_location_alt_outlined, size: 18),
            label: const Text(
              '???????? ?????',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              elevation: 0,
              backgroundColor: const Color(0xFF6FB833),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOrdersPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        _ProfileSectionTitle(title: '? ????????'),
        SizedBox(height: 8),
        _OrderTile(number: '#1542', status: '?????????', total: '80.000 ???'),
        SizedBox(height: 6),
        _OrderTile(number: '#1537', status: '????????', total: '45.000 ???'),
        SizedBox(height: 14),
        _ProfileSectionTitle(title: '??????? ???????'),
        SizedBox(height: 8),
        _OrderTile(number: '#1521', status: '????????', total: '120.000 ???'),
        SizedBox(height: 6),
        _OrderTile(number: '#1513', status: '????????', total: '35.000 ???'),
      ],
    );
  }

  Widget _buildBonusesPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        _BonusBalanceCard(points: '1 250'),
        SizedBox(height: 12),
        _ProfileSectionTitle(title: '??????? ???????'),
        SizedBox(height: 8),
        _BonusHistoryTile(title: '??????? #1542', points: '+120', positive: true),
        SizedBox(height: 6),
        _BonusHistoryTile(title: '???????? ?? ????? #1531', points: '-80', positive: false),
      ],
    );
  }

  Widget _buildSettingsPage() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F3F1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Язык приложения',
            style: TextStyle(
              color: Color(0xFF8C0F16),
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          RadioListTile<String>(
            value: 'Русский',
            groupValue: _selectedLanguage,
            activeColor: const Color(0xFF8C0F16),
            title: const Text('Русский', style: TextStyle(color: Color(0xFF8C0F16))),
            onChanged: (v) {
              if (v == null) return;
              setState(() => _selectedLanguage = v);
            },
          ),
          RadioListTile<String>(
            value: "O'zbekcha",
            groupValue: _selectedLanguage,
            activeColor: const Color(0xFF8C0F16),
            title: const Text("O'zbekcha", style: TextStyle(color: Color(0xFF8C0F16))),
            onChanged: (v) {
              if (v == null) return;
              setState(() => _selectedLanguage = v);
            },
          ),
          RadioListTile<String>(
            value: 'English',
            groupValue: _selectedLanguage,
            activeColor: const Color(0xFF8C0F16),
            title: const Text('English', style: TextStyle(color: Color(0xFF8C0F16))),
            onChanged: (v) {
              if (v == null) return;
              setState(() => _selectedLanguage = v);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showChangePasswordDialog() async {
    final oldController = TextEditingController();
    final newController = TextEditingController();
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFFF7F3F1),
          title: const Text(
            '???????? ??????',
            style: TextStyle(color: Color(0xFF8C0F16), fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: oldController,
                obscureText: true,
                decoration: const InputDecoration(labelText: '?????? ??????'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: newController,
                obscureText: true,
                decoration: const InputDecoration(labelText: '????? ??????'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('??????'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('?????????'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('????? ?? ?????????'),
        content: const Text('??????????? ????????.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('??????')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('?????')),
        ],
      ),
    );
    if (ok == true) _logoutAccount();
  }

  Future<void> _confirmDeleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('??????? ????????'),
        content: const Text('??? ???????? ?????? ????????.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('??????')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('???????')),
        ],
      ),
    );
    if (ok == true) _deleteAccount();
  }

  Widget _buildHeroBanner() {
    return Container(
      height: 180,
      decoration: BoxDecoration(
        color: const Color(0xFFFDFBFA),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            PageView.builder(
              controller: _bannerController,
              itemCount: _bannerImages.length,
              onPageChanged: (index) {
                if (!mounted) return;
                if (_bannerIndex == index) return;
                setState(() => _bannerIndex = index);
              },
              itemBuilder: (context, index) {
                final url = _bannerImages[index];
                return SizedBox.expand(
                  child: Image.network(
                    url,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    filterQuality: FilterQuality.low,
                    gaplessPlayback: true,
                    errorBuilder: (context, error, stack) => Center(
                      child: Image.asset(
                        'assets/icons/logo_v2.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                );
              },
            ),
            if (_bannerImages.length > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 8,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_bannerImages.length, (index) {
                    final active = index == _bannerIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: active ? 14 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: active
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    );
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, {VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F2F0),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                '\u0412\u0441\u0435',
                style: TextStyle(
                  color: Color(0xFF2C2C2C),
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileMenuRow extends StatelessWidget {
  const _ProfileMenuRow({
    required this.icon,
    required this.title,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF7F3F1),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF8C0F16), size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  textAlign: TextAlign.left,
                  style: const TextStyle(
                    color: Color(0xFF8C0F16),
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF8C0F16),
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileSectionTitle extends StatelessWidget {
  const _ProfileSectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({
    required this.number,
    required this.status,
    required this.total,
  });

  final String number;
  final String status;
  final String total;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F3F1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.shopping_bag_outlined, color: Color(0xFF8C0F16)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  number,
                  style: const TextStyle(
                    color: Color(0xFF8C0F16),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  status,
                  style: const TextStyle(
                    color: Color(0xFF8C0F16),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Text(
            total,
            style: const TextStyle(
              color: Color(0xFF8C0F16),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _BonusBalanceCard extends StatelessWidget {
  const _BonusBalanceCard({required this.points});

  final String points;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F3F1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.stars_rounded, color: Color(0xFF6FB833), size: 30),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Текущие бонусы',
              style: TextStyle(
                color: Color(0xFF8C0F16),
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            points,
            style: const TextStyle(
              color: Color(0xFF8C0F16),
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _BonusHistoryTile extends StatelessWidget {
  const _BonusHistoryTile({
    required this.title,
    required this.points,
    required this.positive,
  });

  final String title;
  final String points;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F3F1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            positive ? Icons.add_circle_outline : Icons.remove_circle_outline,
            color: positive ? const Color(0xFF6FB833) : const Color(0xFF8C0F16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Color(0xFF8C0F16),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            points,
            style: TextStyle(
              color: positive ? const Color(0xFF6FB833) : const Color(0xFF8C0F16),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.width,
    required this.title,
    required this.imageUrl,
    this.onTap,
    this.cardHeightScale = 1.0,
  });

  final double width;
  final String title;
  final String imageUrl;
  final VoidCallback? onTap;
  final double cardHeightScale;

  @override
  Widget build(BuildContext context) {
    final scale = width / 99;
    final cardHeight = 114 * scale * cardHeightScale;
    final imageHeight = 92 * scale;
    final radius = 10 * scale;
    final textAreaHeight = (cardHeight - imageHeight).clamp(16 * scale, 26 * scale);
    final dpr = MediaQuery.of(context).devicePixelRatio;
    final imageCacheWidth = (width * dpr).round();
    final imageCacheHeight = (imageHeight * dpr).round();

    return SizedBox(
      width: width,
      height: cardHeight,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF8F5F3),
            borderRadius: BorderRadius.circular(radius),
          ),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(radius),
                ),
                child: imageUrl.isEmpty
                    ? SizedBox(
                        height: imageHeight,
                        width: width,
                        child: Center(
                          child: Image.asset(
                            'assets/icons/logo_v2.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                      )
                    : Image.network(
                        imageUrl,
                        height: imageHeight,
                        width: width,
                        fit: BoxFit.cover,
                        cacheWidth: imageCacheWidth,
                        cacheHeight: imageCacheHeight,
                        filterQuality: FilterQuality.low,
                        errorBuilder: (context, error, stack) => SizedBox(
                          height: imageHeight,
                          width: width,
                          child: Center(
                            child: Image.asset(
                              'assets/icons/logo_v2.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
              ),
              SizedBox(
                height: textAreaHeight,
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6 * scale),
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: const Color(0xFF1A1A1A),
                        fontWeight: FontWeight.w600,
                        fontSize: 8 * scale,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.width,
    required this.title,
    required this.subtitle,
    required this.price,
    required this.imageUrl,
    required this.qty,
    this.onTap,
    this.onAddTap,
    this.onIncreaseTap,
    this.onDecreaseTap,
  });

  final double width;
  final String title;
  final String subtitle;
  final String price;
  final String imageUrl;
  final int qty;
  final VoidCallback? onTap;
  final VoidCallback? onAddTap;
  final VoidCallback? onIncreaseTap;
  final VoidCallback? onDecreaseTap;

  @override
  Widget build(BuildContext context) {
    final scale = width / 78;
    final imageHeight = 78 * scale;
    final titleSize = 7 * scale;
    final subtitleSize = 5 * scale;
    final priceSize = 7 * scale;
    final buttonHeight = 20 * scale;
    final dpr = MediaQuery.of(context).devicePixelRatio;
    final imageCacheWidth = (width * dpr).round();
    final imageCacheHeight = (imageHeight * dpr).round();
    return SizedBox(
      width: width,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10 * scale),
                  child: SizedBox(
                    width: width,
                    height: imageHeight,
                    child: imageUrl.isEmpty
                        ? Center(
                            child: Image.asset(
                              'assets/icons/logo_v2.png',
                              fit: BoxFit.contain,
                            ),
                          )
                        : Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            cacheWidth: imageCacheWidth,
                            cacheHeight: imageCacheHeight,
                            filterQuality: FilterQuality.low,
                            errorBuilder: (context, error, stack) => Center(
                              child: Image.asset(
                                'assets/icons/logo_v2.png',
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                  ),
                ),
                SizedBox(height: 2.4 * scale),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: titleSize,
                  ),
                ),
                SizedBox(height: 2.8 * scale),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: subtitleSize,
                  ),
                ),
                SizedBox(height: 2.8 * scale),
                Text(
                  price,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: priceSize,
                  ),
                ),
                SizedBox(height: 4.2 * scale),
                SizedBox(
                  width: width,
                  height: buttonHeight,
                  child: qty == 0
                      ? OutlinedButton(
                          onPressed: onAddTap,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF2C2C2C),
                            backgroundColor: const Color(0xFFF2EDEC),
                            side: const BorderSide(color: Color(0xFFE0D6D1)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: EdgeInsets.zero,
                            textStyle: TextStyle(fontSize: 7 * scale),
                          ),
                          child: const Text('\u0414\u043e\u0431\u0430\u0432\u0438\u0442\u044c'),
                        )
                      : DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2EDEC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE0D6D1)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: onDecreaseTap,
                                  child: Center(
                                    child: Text(
                                      '-',
                                      style: TextStyle(
                                        fontSize: 8 * scale,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF2C2C2C),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Text(
                                '$qty',
                                style: TextStyle(
                                  fontSize: 7 * scale,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF2C2C2C),
                                ),
                              ),
                              Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: onIncreaseTap,
                                  child: Center(
                                    child: Text(
                                      '+',
                                      style: TextStyle(
                                        fontSize: 8 * scale,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF2C2C2C),
                                      ),
                                    ),
                                  ),
                                ),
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

class _BottomNavBar extends StatelessWidget {
  const _BottomNavBar({
    required this.selectedIndex,
    required this.onSelect,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    const barBg = Color(0xFFF7F2F0);
    final maxWidth =
        (MediaQuery.of(context).size.width - 32).clamp(0.0, double.infinity).toDouble();
    final barWidth = maxWidth.clamp(280.0, 384.0).toDouble();
    final scale = barWidth / 384.0;
    final itemWidth =
        (barWidth / 3.2).clamp(85.0 * scale, 125.0 * scale).toDouble();
    final horizontalPadding = 12.0 * scale;
    final available = barWidth - (horizontalPadding * 2);
    final gap = (available - (itemWidth * 3)) / 2;
    final indicatorLeft = horizontalPadding + (itemWidth + gap) * selectedIndex;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Center(
        child: SizedBox(
          width: barWidth,
          height: 64 * scale,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: barBg,
              borderRadius: BorderRadius.circular(10 * scale),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.22),
                  blurRadius: 26 * scale,
                  offset: Offset(0, 10 * scale),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10 * scale),
              child: Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    left: indicatorLeft,
                    top: 7 * scale,
                    width: itemWidth,
                    height: 50 * scale,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF6FB833),
                        borderRadius: BorderRadius.circular(10 * scale),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.center,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _NavItem(
                            width: itemWidth,
                            scale: scale,
                            assetPath: 'assets/icons/home.svg',
                            label: '\u0413\u043b\u0430\u0432\u043d\u0430\u044f',
                            isSelected: selectedIndex == 0,
                            onTap: () => onSelect(0),
                          ),
                          _NavItem(
                            width: itemWidth,
                            scale: scale,
                            assetPath: 'assets/icons/categories.svg',
                            label: '\u041a\u0430\u0442\u0435\u0433\u043e\u0440\u0438\u0438',
                            isSelected: selectedIndex == 1,
                            onTap: () => onSelect(1),
                          ),
                          _NavItem(
                            width: itemWidth,
                            scale: scale,
                            assetPath: 'assets/icons/profile.svg',
                            label: '\u041f\u0440\u043e\u0444\u0438\u043b\u044c',
                            isSelected: selectedIndex == 2,
                            iconSize: 22,
                            onTap: () => onSelect(2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.width,
    required this.scale,
    required this.assetPath,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.iconSize,
  });

  final double width;
  final double scale;
  final String assetPath;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: width,
        height: 50 * scale,
        padding: EdgeInsets.symmetric(horizontal: 8 * scale),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(10 * scale),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset(
                assetPath,
                width: (iconSize ?? 20) * scale,
                height: (iconSize ?? 20) * scale,
                colorFilter: ColorFilter.mode(
                  isSelected ? Colors.white : Colors.black87,
                  BlendMode.srcIn,
                ),
              ),
              SizedBox(height: 2 * scale),
              Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12 * scale,
                  color: isSelected ? Colors.white : Colors.black87,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.onCartTap,
    required this.hasCartItems,
  });

  final VoidCallback onCartTap;
  final bool hasCartItems;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 46,
          height: 46,
          child: Center(
            child: Image.asset(
              'assets/icons/logo_v2.png',
              width: 28,
              height: 28,
              fit: BoxFit.contain,
            ),
          ),
        ),
        const Spacer(),
        Image.asset(
          'assets/icons/logo_v3.png',
          height: 30,
          fit: BoxFit.contain,
        ),
        const Spacer(),
        SizedBox(
          width: 46,
          height: 46,
          child: InkWell(
            onTap: onCartTap,
            borderRadius: BorderRadius.circular(23),
            child: Center(
              child: _CartIcon(
                hasCartItems: hasCartItems,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TopBarWithTitle extends StatelessWidget {
  const _TopBarWithTitle({
    required this.title,
    required this.onCartTap,
    required this.hasCartItems,
  });

  final String title;
  final VoidCallback onCartTap;
  final bool hasCartItems;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 46,
          height: 46,
          child: Center(
            child: Image.asset(
              'assets/icons/logo_v2.png',
              width: 28,
              height: 28,
              fit: BoxFit.contain,
            ),
          ),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        SizedBox(
          width: 46,
          height: 46,
          child: InkWell(
            onTap: onCartTap,
            borderRadius: BorderRadius.circular(23),
            child: Center(
              child: _CartIcon(
                hasCartItems: hasCartItems,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TopBarWithBack extends StatelessWidget {
  const _TopBarWithBack({
    required this.title,
    required this.onBack,
    required this.onCartTap,
    required this.hasCartItems,
  });

  final String title;
  final VoidCallback onBack;
  final VoidCallback onCartTap;
  final bool hasCartItems;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 46,
          height: 46,
          child: IconButton(
            onPressed: onBack,
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        SizedBox(
          width: 46,
          height: 46,
          child: InkWell(
            onTap: onCartTap,
            borderRadius: BorderRadius.circular(23),
            child: Center(
              child: _CartIcon(
                hasCartItems: hasCartItems,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CartIcon extends StatelessWidget {
  const _CartIcon({
    required this.hasCartItems,
  });

  final bool hasCartItems;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 32,
      height: 32,
      child: SvgPicture.asset(
        hasCartItems ? 'assets/icons/cart_active.svg' : 'assets/icons/cart.svg',
        fit: BoxFit.contain,
        colorFilter: null,
      ),
    );
  }
}

class _CartTopBar extends StatelessWidget {
  const _CartTopBar({
    required this.title,
    required this.onBack,
    required this.onClear,
  });

  final String title;
  final VoidCallback onBack;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 46,
          height: 46,
          child: IconButton(
            onPressed: onBack,
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        SizedBox(
          width: 46,
          height: 46,
          child: InkWell(
            onTap: onClear,
            borderRadius: BorderRadius.circular(23),
            child: Center(
              child: SizedBox(
                width: 32,
                height: 32,
                child: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CartTotalRow extends StatelessWidget {
  const _CartTotalRow({
    required this.label,
    required this.value,
    this.isBold = false,
  });

  final String label;
  final String value;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 14,
      fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
      color: const Color(0xFF2C2C2C),
    );
    return Row(
      children: [
        Text(label, style: style.copyWith(color: Colors.grey[700])),
        const Spacer(),
        Text(value, style: style),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: const [
          Icon(Icons.search, color: Colors.black87, size: 20),
          SizedBox(width: 10),
          Text(
            '\u041f\u043e\u0438\u0441\u043a',
            style: TextStyle(
              color: Colors.black87,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
