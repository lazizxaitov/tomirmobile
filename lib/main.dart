import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yandex_mapkit/yandex_mapkit.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'dart:convert';
import 'dart:ui';

enum _ProfilePage {
  main,
  addresses,
  orders,
  orderDetails,
  bonuses,
  settings,
}

enum _CheckoutOrderType { delivery, pickup }

enum _CheckoutPaymentMethod { card, cash }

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
        fontFamily: 'Montserrat',
        textTheme: ThemeData.light().textTheme.apply(
          bodyColor: Colors.white,
          displayColor: Colors.white,
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: const Color(0xFFF7F3F1),
          titleTextStyle: const TextStyle(
            color: Color(0xFF8C0F16),
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          contentTextStyle: const TextStyle(
            color: Color(0xFF8C0F16),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF8C0F16),
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          labelStyle: TextStyle(
            color: Color(0xFF8C0F16),
            fontWeight: FontWeight.w600,
          ),
          floatingLabelStyle: TextStyle(
            color: Color(0xFF8C0F16),
            fontWeight: FontWeight.w700,
          ),
          hintStyle: TextStyle(
            color: Color(0x998C0F16),
          ),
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
  static const _prefsKeyAuthorized = 'profile_authorized';
  static const _prefsKeyUserName = 'profile_user_name';
  static const _prefsKeyUserPhone = 'profile_user_phone';
  static const _prefsKeyCustomerId = 'profile_customer_id';
  static const _prefsKeyLanguage = 'profile_language';
  static const _prefsKeyLanguageChosen = 'profile_language_chosen';
  static const _prefsKeyAddresses = 'profile_addresses_json';
  static const _prefsKeyActiveOrders = 'profile_active_orders_json';
  static const _prefsKeyOrderHistory = 'profile_order_history_json';
  static const _prefsKeyBonusPoints = 'profile_bonus_points';
  static const _prefsKeyBonusHistory = 'profile_bonus_history_json';
  static const _prefsKeyBootstrapCache = 'bootstrap_cache_json';
  static const _prefsKeyBootstrapCacheTs = 'bootstrap_cache_ts';
  static const _defaultApiBaseUrl = 'https://tomir-admin.uz';
  static const _apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: _defaultApiBaseUrl,
  );
  static const _mobileApiKey = String.fromEnvironment(
    'MOBILE_API_KEY',
    defaultValue: '',
  );

  int _selectedIndex = 0;
  String? _selectedCategoryTitle;
  Map<String, String>? _selectedProduct;
  final PageController _detailController = PageController();
  late final PageController _bannerController;
  int _bannerIndex = 0;
  int _detailPage = 0;
  bool _isImageFullscreen = false;
  bool _showCart = false;
  bool _showCheckout = false;
  bool _showAuth = false;
  bool _showRegister = false;
  bool _isAuthorized = false;
  String _userFullName = '';
  String _userPhone = '+998';
  int? _customerId;
  _ProfilePage _profilePage = _ProfilePage.main;
  Map<String, String>? _openedOrder;
  String _selectedLanguage = 'ru';
  bool _authOpenedFromCheckout = false;
  bool _didPrecacheImages = false;
  bool _languageChooserShown = false;
  bool _showSplash = true;
  bool _splashMinElapsed = false;
  bool _bootstrapCompleted = false;
  bool _isBootstrapLoading = true;
  bool _bootstrapReady = false;
  String? _authError;
  String? _bootstrapError;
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
  final TextEditingController _checkoutBonusController =
      TextEditingController();
  final TextEditingController _checkoutCommentController =
      TextEditingController();
  final TextEditingController _categoriesSearchController =
      TextEditingController();
  final TextEditingController _productsSearchController =
      TextEditingController();
  final List<Map<String, dynamic>> _cartItems = [];
  List<Map<String, dynamic>> _checkoutItems = [];
  _CheckoutOrderType _checkoutOrderType = _CheckoutOrderType.delivery;
  _CheckoutPaymentMethod _checkoutPaymentMethod = _CheckoutPaymentMethod.card;
  bool _checkoutUseBonus = false;
  String? _checkoutPickupPoint;
  String? _checkoutAddress;
  bool _isCheckoutSubmitting = false;
  bool _isCategoryLoading = false;
  final List<String> _userAddresses = [];
  final Map<String, int> _addressIdByValue = {};
  final List<Map<String, String>> _activeOrders = [];
  final List<Map<String, String>> _orderHistory = [];
  int _bonusPoints = 0;
  final List<Map<String, dynamic>> _bonusHistory = [];
  Timer? _ordersRefreshTimer;
  String _companyName = '';
  String _companyAddress = '';
  String _companyPhone = '';
  String _companyWorkTime = '';
  String _companyDescription = '';
  Timer? _splashTimer;

  static const Map<String, Map<String, String>> _i18n = {
    'ru': {
      'home': '\u0413\u043b\u0430\u0432\u043d\u0430\u044f',
      'categories': '\u041a\u0430\u0442\u0435\u0433\u043e\u0440\u0438\u0438',
      'profile': '\u041f\u0440\u043e\u0444\u0438\u043b\u044c',
      'search': '\u041f\u043e\u0438\u0441\u043a',
      'top_products': '\u0422\u043e\u043f \u0442\u043e\u0432\u0430\u0440\u044b',
      'deals': '\u0421\u043a\u0438\u0434\u043a\u0438 \u0438 \u0430\u043a\u0446\u0438\u0438',
      'all': '\u0412\u0441\u0435',
      'cart': '\u041a\u043e\u0440\u0437\u0438\u043d\u0430',
      'add': '\u0414\u043e\u0431\u0430\u0432\u0438\u0442\u044c',
      'checkout': '\u041e\u043f\u043b\u0430\u0442\u0438\u0442\u044c',
      'language': '\u042f\u0437\u044b\u043a \u043f\u0440\u0438\u043b\u043e\u0436\u0435\u043d\u0438\u044f',
      'no_login': '\u041d\u0435 \u0432\u044b\u043f\u043e\u043b\u043d\u0435\u043d \u0432\u0445\u043e\u0434',
      'login': '\u0412\u043e\u0439\u0442\u0438',
      'register': '\u0417\u0430\u0440\u0435\u0433\u0438\u0441\u0442\u0440\u0438\u0440\u043e\u0432\u0430\u0442\u044c\u0441\u044f',
      'continue_auth': '\u0412\u043e\u0439\u0434\u0438\u0442\u0435 \u0438\u043b\u0438 \u0437\u0430\u0440\u0435\u0433\u0438\u0441\u0442\u0440\u0438\u0440\u0443\u0439\u0442\u0435\u0441\u044c, \u0447\u0442\u043e\u0431\u044b \u043f\u0440\u043e\u0434\u043e\u043b\u0436\u0438\u0442\u044c.',
      'addresses': '\u041c\u043e\u0438 \u0410\u0434\u0440\u0435\u0441\u0430',
      'orders': '\u041c\u043e\u0438 \u0437\u0430\u043a\u0430\u0437\u044b',
      'bonuses': '\u041c\u043e\u0438 \u0411\u043e\u043d\u0443\u0441\u044b',
      'settings': '\u041d\u0430\u0441\u0442\u0440\u043e\u0439\u043a\u0438',
      'edit_profile': '\u0420\u0435\u0434\u0430\u043a\u0442\u0438\u0440\u043e\u0432\u0430\u0442\u044c \u043f\u0440\u043e\u0444\u0438\u043b\u044c',
      'save': '\u0421\u043e\u0445\u0440\u0430\u043d\u0438\u0442\u044c',
      'cancel': '\u041e\u0442\u043c\u0435\u043d\u0430',
      'full_name': '\u0418\u043c\u044f \u0438 \u0444\u0430\u043c\u0438\u043b\u0438\u044f',
      'phone_invalid': '\u041f\u0440\u043e\u0432\u0435\u0440\u044c\u0442\u0435 \u043d\u043e\u043c\u0435\u0440 \u0442\u0435\u043b\u0435\u0444\u043e\u043d\u0430',
      'profile_save_error': '\u041d\u0435 \u0443\u0434\u0430\u043b\u043e\u0441\u044c \u0441\u043e\u0445\u0440\u0430\u043d\u0438\u0442\u044c \u043f\u0440\u043e\u0444\u0438\u043b\u044c',
      'change_password': '\u0418\u0437\u043c\u0435\u043d\u0438\u0442\u044c \u043f\u0430\u0440\u043e\u043b\u044c',
      'logout': '\u0412\u044b\u0439\u0442\u0438 \u0438\u0437 \u0430\u043a\u043a\u0430\u0443\u043d\u0442\u0430',
      'delete_account': '\u0423\u0434\u0430\u043b\u0438\u0442\u044c \u0430\u043a\u043a\u0430\u0443\u043d\u0442',
      'product': '\u0422\u043e\u0432\u0430\u0440',
      'user': '\u041f\u043e\u043b\u044c\u0437\u043e\u0432\u0430\u0442\u0435\u043b\u044c',
      'no_addresses': '\u0410\u0434\u0440\u0435\u0441\u0430 \u043f\u043e\u043a\u0430 \u043d\u0435 \u0434\u043e\u0431\u0430\u0432\u043b\u0435\u043d\u044b',
      'add_address': '\u0414\u043e\u0431\u0430\u0432\u0438\u0442\u044c \u0430\u0434\u0440\u0435\u0441',
      'in_progress': '\u0412 \u043f\u0440\u043e\u0446\u0435\u0441\u0441\u0435',
      'no_active_orders': '\u041d\u0435\u0442 \u0430\u043a\u0442\u0438\u0432\u043d\u044b\u0445 \u0437\u0430\u043a\u0430\u0437\u043e\u0432',
      'order_history': '\u0418\u0441\u0442\u043e\u0440\u0438\u044f \u0437\u0430\u043a\u0430\u0437\u043e\u0432',
      'bonus_history': '\u0418\u0441\u0442\u043e\u0440\u0438\u044f \u0431\u043e\u043d\u0443\u0441\u043e\u0432',
      'order_success_title': '\u0417\u0430\u043a\u0430\u0437 \u0443\u0441\u043f\u0435\u0448\u043d\u043e \u043e\u0444\u043e\u0440\u043c\u043b\u0435\u043d',
      'order_success_subtitle': '\u0412\u0430\u0448 \u0437\u0430\u043a\u0430\u0437 \u043f\u0440\u0438\u043d\u044f\u0442 \u0432 \u0440\u0430\u0431\u043e\u0442\u0443.',
      'to_orders': '\u041a \u0437\u0430\u043a\u0430\u0437\u0443',
      'to_home': '\u0412 \u0433\u043b\u0430\u0432\u043d\u043e\u0435 \u043c\u0435\u043d\u044e',
      'order_status_in_progress': '\u0412 \u043f\u0440\u043e\u0446\u0435\u0441\u0441\u0435',
      'order_status_done': '\u0417\u0430\u0432\u0435\u0440\u0448\u0435\u043d',
      'order_status_accepted': '\u041f\u0440\u0438\u043d\u044f\u0442',
      'order_status_delivering': '\u0412 \u0434\u043e\u0441\u0442\u0430\u0432\u043a\u0435',
      'order_status_delivered': '\u0414\u043e\u0441\u0442\u0430\u0432\u043b\u0435\u043d',
      'order_status_canceled': '\u041e\u0442\u043c\u0435\u043d\u0435\u043d',
      'orders_empty': '\u0417\u0430\u043a\u0430\u0437\u043e\u0432 \u043f\u043e\u043a\u0430 \u043d\u0435\u0442',
      'order_items_title': '\u0422\u043e\u0432\u0430\u0440\u044b \u0432 \u0437\u0430\u043a\u0430\u0437\u0435',
      'courier_info': '\u0414\u0430\u043d\u043d\u044b\u0435 \u0434\u043e\u0441\u0442\u0430\u0432\u0449\u0438\u043a\u0430',
      'courier_name': '\u0418\u043c\u044f',
      'courier_phone': '\u0422\u0435\u043b\u0435\u0444\u043e\u043d',
      'courier_car': '\u041c\u0430\u0448\u0438\u043d\u0430',
      'call_courier': '\u041f\u043e\u0437\u0432\u043e\u043d\u0438\u0442\u044c \u0434\u043e\u0441\u0442\u0430\u0432\u0449\u0438\u043a\u0443',
      'order_details': '\u0414\u0435\u0442\u0430\u043b\u0438 \u0437\u0430\u043a\u0430\u0437\u0430',
      'order_number': '\u041d\u043e\u043c\u0435\u0440',
      'order_status': '\u0421\u0442\u0430\u0442\u0443\u0441',
      'order_total': '\u0421\u0443\u043c\u043c\u0430',
      'order_date': '\u0414\u0430\u0442\u0430',
      'order_items_count': '\u0422\u043e\u0432\u0430\u0440\u043e\u0432',
      'close': '\u0417\u0430\u043a\u0440\u044b\u0442\u044c',
      'bonus_spent_order': '\u0421\u043f\u0438\u0441\u0430\u043d\u0438\u0435 \u043d\u0430 \u0437\u0430\u043a\u0430\u0437',
      'bonus_earned_order': '\u041d\u0430\u0447\u0438\u0441\u043b\u0435\u043d\u0438\u0435 \u0437\u0430 \u0437\u0430\u043a\u0430\u0437',
      'no_results': '\u041d\u0438\u0447\u0435\u0433\u043e \u043d\u0435 \u043d\u0430\u0439\u0434\u0435\u043d\u043e',
    },
    'uz': {
      'home': 'Bosh sahifa',
      'categories': 'Kategoriyalar',
      'profile': 'Profil',
      'search': 'Qidiruv',
      'top_products': 'Top mahsulotlar',
      'deals': 'Chegirmalar',
      'all': 'Barchasi',
      'cart': 'Savat',
      'add': "Qo'shish",
      'checkout': "To'lash",
      'language': 'Ilova tili',
      'no_login': 'Tizimga kirilmagan',
      'login': 'Kirish',
      'register': "Ro'yxatdan o'tish",
      'continue_auth': "Davom etish uchun tizimga kiring yoki ro'yxatdan o'ting.",
      'addresses': 'Mening manzillarim',
      'orders': 'Mening buyurtmalarim',
      'bonuses': 'Mening bonuslarim',
      'settings': 'Sozlamalar',
      'edit_profile': 'Profilni tahrirlash',
      'save': 'Saqlash',
      'cancel': 'Bekor qilish',
      'full_name': 'Ism va familiya',
      'phone_invalid': 'Telefon raqamini tekshiring',
      'profile_save_error': 'Profilni saqlab bo\'lmadi',
      'change_password': "Parolni o'zgartirish",
      'logout': 'Akkountdan chiqish',
      'delete_account': "Akkountni o'chirish",
      'product': 'Mahsulot',
      'user': 'Foydalanuvchi',
      'no_addresses': "Manzillar hali qo'shilmagan",
      'add_address': "Manzil qo'shish",
      'in_progress': 'Jarayonda',
      'no_active_orders': "Faol buyurtmalar yo'q",
      'order_history': 'Buyurtmalar tarixi',
      'bonus_history': 'Bonuslar tarixi',
      'order_success_title': 'Buyurtma muvaffaqiyatli yaratildi',
      'order_success_subtitle': 'Buyurtmangiz qabul qilindi.',
      'to_orders': 'Buyurtmalarga',
      'to_home': 'Bosh menyuga',
      'order_status_in_progress': 'Jarayonda',
      'order_status_done': 'Yakunlangan',
      'order_status_accepted': 'Qabul qilindi',
      'order_status_delivering': 'Yetkazilmoqda',
      'order_status_delivered': 'Yetkazildi',
      'order_status_canceled': 'Bekor qilindi',
      'orders_empty': 'Buyurtmalar hali yo\'q',
      'order_items_title': 'Buyurtmadagi mahsulotlar',
      'courier_info': 'Yetkazuvchi ma\'lumotlari',
      'courier_name': 'Ism',
      'courier_phone': 'Telefon',
      'courier_car': 'Mashina',
      'call_courier': 'Yetkazuvchiga qo\'ng\'iroq qilish',
      'order_details': 'Buyurtma tafsilotlari',
      'order_number': 'Raqam',
      'order_status': 'Holat',
      'order_total': 'Summa',
      'order_date': 'Sana',
      'order_items_count': 'Mahsulotlar',
      'close': 'Yopish',
      'bonus_spent_order': 'Buyurtma uchun yechildi',
      'bonus_earned_order': 'Buyurtma uchun berildi',
      'no_results': 'Hech narsa topilmadi',
    },
  };

  bool get _isUz => _selectedLanguage == 'uz';

  String _t(String key) =>
      _i18n[_selectedLanguage]?[key] ?? _i18n['ru']![key] ?? key;
  String _tr(String ru, String uz) => _isUz ? uz : ru;

  String _localText(Map<String, String> item, String field) {
    final localized = _isUz ? item['${field}_uz'] : item['${field}_ru'];
    if (localized != null && localized.isNotEmpty) return localized;
    return item[field] ?? '';
  }

  Map<String, String> _localizedProduct(Map<String, String> item) {
    final copy = Map<String, String>.from(item);
    copy['title'] = _localText(item, 'title');
    copy['subtitle'] = _localText(item, 'subtitle');
    return copy;
  }

  String _productCategoryTitle(Map<String, String> product) {
    final fromProduct = _isUz
        ? (product['category_title_uz'] ?? '')
        : (product['category_title_ru'] ?? '');
    if (fromProduct.trim().isNotEmpty) return fromProduct.trim();
    if ((_selectedCategoryTitle ?? '').trim().isNotEmpty) {
      return _selectedCategoryTitle!.trim();
    }
    return _t('categories');
  }

  void _safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  Uri _apiUri(String path) => Uri.parse('$_apiBaseUrl$path');

  Map<String, String> _apiHeaders() {
    final headers = <String, String>{
      'Content-Type': 'application/json',
    };
    if (_mobileApiKey.trim().isNotEmpty) {
      headers['x-api-key'] = _mobileApiKey.trim();
    }
    return headers;
  }

  String _normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('998') && digits.length >= 12) {
      return '+${digits.substring(0, 12)}';
    }
    return raw.trim();
  }

  List<Map<String, String>> _decodeStringMapList(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map(
            (e) => e.map(
              (key, value) => MapEntry(key.toString(), value.toString()),
            ),
          )
          .toList();
    } catch (_) {
      return [];
    }
  }

  List<Map<String, dynamic>> _decodeDynamicMapList(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _loadPersistedProfileData() async {
    SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } on MissingPluginException {
      // Plugin is not ready on this platform/session yet.
      return;
    } catch (_) {
      return;
    }
    final authorized = prefs.getBool(_prefsKeyAuthorized);
    final name = prefs.getString(_prefsKeyUserName);
    final phone = prefs.getString(_prefsKeyUserPhone);
    final customerId = prefs.getInt(_prefsKeyCustomerId);
    final language = prefs.getString(_prefsKeyLanguage);
    final languageChosen = prefs.getBool(_prefsKeyLanguageChosen) ?? false;
    final addressesRaw = prefs.getString(_prefsKeyAddresses);
    final activeOrdersRaw = prefs.getString(_prefsKeyActiveOrders);
    final orderHistoryRaw = prefs.getString(_prefsKeyOrderHistory);
    final bonusPoints = prefs.getInt(_prefsKeyBonusPoints);
    final bonusHistoryRaw = prefs.getString(_prefsKeyBonusHistory);

    if (!mounted) return;
    setState(() {
      _isAuthorized = authorized ?? _isAuthorized;
      _userFullName = name ?? _userFullName;
      _userPhone = phone ?? _userPhone;
      _customerId = customerId ?? _customerId;
      final savedLang = language ?? _selectedLanguage;
      if (savedLang == 'Русский') {
        _selectedLanguage = 'ru';
      } else if (savedLang == "O'zbekcha") {
        _selectedLanguage = 'uz';
      } else {
        _selectedLanguage = savedLang;
      }

      if (addressesRaw != null) {
        final decoded = _decodeStringMapList(addressesRaw)
            .map((e) => e['value'] ?? '')
            .where((e) => e.isNotEmpty)
            .toList();
        if (decoded.isNotEmpty) {
          _userAddresses
            ..clear()
            ..addAll(decoded);
        }
      }

      if (activeOrdersRaw != null) {
        final decoded = _decodeStringMapList(activeOrdersRaw);
        _activeOrders
          ..clear()
          ..addAll(decoded);
      }

      if (orderHistoryRaw != null) {
        final decoded = _decodeStringMapList(orderHistoryRaw);
        _orderHistory
          ..clear()
          ..addAll(decoded);
      }

      _bonusPoints = bonusPoints ?? _bonusPoints;

      if (bonusHistoryRaw != null) {
        final decoded = _decodeDynamicMapList(bonusHistoryRaw);
        _bonusHistory
          ..clear()
          ..addAll(decoded);
      }
    });

    final shouldAskLanguage = !languageChosen && language == null;
    if (shouldAskLanguage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showInitialLanguageDialog(prefs);
      });
    } else if (language != null && !languageChosen) {
      await prefs.setBool(_prefsKeyLanguageChosen, true);
    }

    if (_isAuthorized && _customerId != null) {
      unawaited(_syncAuthorizedData());
    }
  }

  Future<void> _showInitialLanguageDialog(SharedPreferences prefs) async {
    if (!mounted || _languageChooserShown) return;
    _languageChooserShown = true;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFFF7F3F1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Выберите язык / Tilni tanlang',
            style: TextStyle(
              color: Color(0xFF8C0F16),
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: () async {
                    if (!mounted) return;
                    setState(() => _selectedLanguage = 'ru');
                    await prefs.setString(_prefsKeyLanguage, 'ru');
                    await prefs.setBool(_prefsKeyLanguageChosen, true);
                    if (!context.mounted) return;
                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6FB833),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Русский'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton(
                  onPressed: () async {
                    if (!mounted) return;
                    setState(() => _selectedLanguage = 'uz');
                    await prefs.setString(_prefsKeyLanguage, 'uz');
                    await prefs.setBool(_prefsKeyLanguageChosen, true);
                    if (!context.mounted) return;
                    Navigator.of(context).pop();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF8C0F16),
                    side: const BorderSide(color: Color(0xFF8C0F16)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text("O'zbekcha"),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _persistProfileData() async {
    SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } on MissingPluginException {
      // Plugin is not ready on this platform/session yet.
      return;
    } catch (_) {
      return;
    }
    await prefs.setBool(_prefsKeyAuthorized, _isAuthorized);
    await prefs.setString(_prefsKeyUserName, _userFullName);
    await prefs.setString(_prefsKeyUserPhone, _userPhone);
    if (_customerId != null) {
      await prefs.setInt(_prefsKeyCustomerId, _customerId!);
    } else {
      await prefs.remove(_prefsKeyCustomerId);
    }
    await prefs.setString(_prefsKeyLanguage, _selectedLanguage);
    await prefs.setString(
      _prefsKeyAddresses,
      jsonEncode(_userAddresses.map((e) => {'value': e}).toList()),
    );
    await prefs.setString(_prefsKeyActiveOrders, jsonEncode(_activeOrders));
    await prefs.setString(_prefsKeyOrderHistory, jsonEncode(_orderHistory));
    await prefs.setInt(_prefsKeyBonusPoints, _bonusPoints);
    await prefs.setString(_prefsKeyBonusHistory, jsonEncode(_bonusHistory));
  }

  final List<Map<String, String>> _categories = [];

  final List<Map<String, String>> _topProducts = [];

  final List<Map<String, String>> _deals = [];
  final List<Map<String, String>> _categoryProducts = [];
  final Map<String, List<Map<String, String>>> _categoryProductsCache = {};

  final List<String> _bannerImages = [];
  final List<String> _pickupPoints = [];

  List<Map<String, String>> get _localizedCategories {
    return _categories
        .map((e) => Map<String, String>.from(e))
        .map(
          (item) => {
            'title': _localText(item, 'title'),
            'image': item['image'] ?? '',
          },
        )
        .toList(growable: false);
  }

  List<Map<String, String>> get _localizedTopProducts {
    return _topProducts
        .map((e) => _localizedProduct(Map<String, String>.from(e)))
        .toList(growable: false);
  }

  List<Map<String, String>> get _localizedDeals {
    return _deals
        .map((e) => _localizedProduct(Map<String, String>.from(e)))
        .toList(growable: false);
  }

  String _formatSum(num value) {
    final asInt = value.round();
    final raw = asInt.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < raw.length; i++) {
      final fromEnd = raw.length - i;
      buffer.write(raw[i]);
      if (fromEnd > 1 && fromEnd % 3 == 1) {
        buffer.write(' ');
      }
    }
    final sumLabel = _isUz ? "so'm" : 'сум';
    return '${buffer.toString().trim()} $sumLabel';
  }

  num _numFromDynamic(dynamic raw) {
    if (raw is num) return raw;
    return num.tryParse(raw?.toString() ?? '') ?? 0;
  }

  String _absoluteUrl(String raw) {
    final url = raw.trim();
    if (url.isEmpty) return '';
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    if (url.startsWith('/')) return '$_apiBaseUrl$url';
    return '$_apiBaseUrl/$url';
  }

  List<String> _productImages(Map<String, String> product) {
    final raw = product['images'] ?? '';
    final parsed = raw
        .split('|||')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    if (parsed.isNotEmpty) return parsed;
    final single = (product['image'] ?? '').trim();
    if (single.isNotEmpty) return [single];
    return [''];
  }

  Map<String, String> _parseProductRow(
    Map<String, dynamic> row, {
    required Map<String, String> categoryTitleRuById,
    required Map<String, String> categoryTitleUzById,
    String fallbackCategoryRu = '',
    String fallbackCategoryUz = '',
  }) {
    final images = (row['images'] as List<dynamic>? ?? const []);
    final imageUrls = images
        .map((e) => _absoluteUrl(e.toString()))
        .where((url) => url.isNotEmpty)
        .toList(growable: false);
    final image = imageUrls.isNotEmpty ? imageUrls.first : '';
    final categoryId = (row['category_id'] ?? '').toString();
    final isPromo = (row['is_promo'] ?? 0).toString() == '1';
    final isTop = (row['is_top'] ?? 0).toString() == '1';
    final basePrice = _numFromDynamic(row['price']);
    final promoPrice = _numFromDynamic(
      row['promo_price'] ?? row['discounted_price'],
    );
    final oldPrice = _numFromDynamic(row['old_price']);
    final currentPrice = isPromo && promoPrice > 0 ? promoPrice : basePrice;
    final oldPriceDisplay =
        isPromo && oldPrice > 0 ? _formatSum(oldPrice) : '';

    return <String, String>{
      'id': (row['id'] ?? '').toString(),
      'category_id': categoryId,
      'category_title_ru':
          (row['category_name_ru'] ?? '').toString().trim().isNotEmpty
          ? (row['category_name_ru'] ?? '').toString()
          : (categoryTitleRuById[categoryId] ?? fallbackCategoryRu),
      'category_title_uz':
          (row['category_name_uz'] ?? '').toString().trim().isNotEmpty
          ? (row['category_name_uz'] ?? '').toString()
          : (categoryTitleUzById[categoryId] ?? fallbackCategoryUz),
      'title_ru': (row['title_ru'] ?? '').toString(),
      'title_uz': (row['title_uz'] ?? '').toString(),
      'title': (row['title_ru'] ?? '').toString(),
      'subtitle_ru': (row['description_text_ru'] ?? '').toString(),
      'subtitle_uz': (row['description_text_uz'] ?? '').toString(),
      'subtitle': (row['description_text_ru'] ?? '').toString(),
      'price': _formatSum(currentPrice),
      'old_price_display': oldPriceDisplay,
      'is_promo': isPromo ? '1' : '0',
      'is_top': isTop ? '1' : '0',
      'image': image,
      'images': imageUrls.join('|||'),
    };
  }

  bool _applyBootstrapData(Map<String, dynamic> data) {
    final banners = (data['banners'] as List<dynamic>? ?? const []);
    final categories = (data['categories'] as List<dynamic>? ?? const []);
    final products = (data['products'] as List<dynamic>? ?? const []);
    final branches = (data['branches'] as List<dynamic>? ?? const []);
    final company = data['company'] as Map<String, dynamic>?;

    final nextBannerImages = banners
        .map((row) => row as Map<String, dynamic>)
        .map((row) => _absoluteUrl((row['image_url'] ?? '').toString()))
        .where((url) => url.isNotEmpty)
        .toList(growable: false);

    final nextCategories = categories
        .map((row) => row as Map<String, dynamic>)
        .map(
          (row) => <String, String>{
            'id': (row['id'] ?? '').toString(),
            'title_ru': (row['name_ru'] ?? '').toString(),
            'title_uz': (row['name_uz'] ?? '').toString(),
            'title': (row['name_ru'] ?? '').toString(),
            'image': _absoluteUrl((row['image_url'] ?? '').toString()),
          },
        )
        .where((row) => (row['title_ru'] ?? '').isNotEmpty)
        .toList(growable: false);
    final categoryTitleRuById = <String, String>{
      for (final c in nextCategories)
        (c['id'] ?? ''): (c['title_ru'] ?? '').toString(),
    };
    final categoryTitleUzById = <String, String>{
      for (final c in nextCategories)
        (c['id'] ?? ''): (c['title_uz'] ?? '').toString(),
    };

    final allProducts = products
        .map((row) => row as Map<String, dynamic>)
        .where((row) => (row['is_active'] ?? 1) == 1)
        .map(
          (row) => _parseProductRow(
            row,
            categoryTitleRuById: categoryTitleRuById,
            categoryTitleUzById: categoryTitleUzById,
          ),
        )
        .where((row) => (row['title_ru'] ?? '').isNotEmpty)
        .toList(growable: false);
    final topProductsRows =
        (data['topProducts'] as List<dynamic>? ??
            data['top_products'] as List<dynamic>? ??
            const []);
    final promoProductsRows =
        (data['promoProducts'] as List<dynamic>? ??
            data['promo_products'] as List<dynamic>? ??
            const []);
    final nextTopProducts = topProductsRows.isNotEmpty
        ? topProductsRows
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .where((row) => (row['is_active'] ?? 1) == 1)
            .map(
              (row) => _parseProductRow(
                row,
                categoryTitleRuById: categoryTitleRuById,
                categoryTitleUzById: categoryTitleUzById,
              ),
            )
            .where((row) => (row['title_ru'] ?? '').isNotEmpty)
            .toList(growable: false)
        : allProducts.where((p) => (p['is_top'] ?? '') == '1').toList(growable: false);
    final nextPromoProducts = promoProductsRows.isNotEmpty
        ? promoProductsRows
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .where((row) => (row['is_active'] ?? 1) == 1)
            .map(
              (row) => _parseProductRow(
                row,
                categoryTitleRuById: categoryTitleRuById,
                categoryTitleUzById: categoryTitleUzById,
              ),
            )
            .where((row) => (row['title_ru'] ?? '').isNotEmpty)
            .toList(growable: false)
        : allProducts
              .where((p) => (p['is_promo'] ?? '') == '1')
              .toList(growable: false);

    final nextPickupPoints = branches
        .map((row) => row as Map<String, dynamic>)
        .where((row) => (row['is_active'] ?? 1) == 1)
        .map((row) {
          final name = (row['name'] ?? row['title'] ?? '').toString().trim();
          final address = (row['address'] ?? '').toString().trim();
          if (name.isNotEmpty && address.isNotEmpty) return '$name: $address';
          return name.isNotEmpty ? name : address;
        })
        .where((e) => e.isNotEmpty)
        .toList(growable: false);

    if (!mounted) return false;
    setState(() {
      _categoryProductsCache.clear();
      _bannerImages
        ..clear()
        ..addAll(nextBannerImages);

      _categories
        ..clear()
        ..addAll(nextCategories);

      _topProducts
        ..clear()
        ..addAll((nextTopProducts.isNotEmpty ? nextTopProducts : allProducts).take(8));

      _deals
        ..clear()
        ..addAll((nextPromoProducts.isNotEmpty ? nextPromoProducts : allProducts).take(8));

      _pickupPoints
        ..clear()
        ..addAll(nextPickupPoints);

      _companyName = (company?['name'] ?? company?['title'] ?? '').toString();
      _companyAddress = (company?['address'] ?? '').toString();
      _companyPhone = (company?['phone'] ?? '').toString();
      _companyWorkTime =
          (company?['work_time'] ?? company?['working_hours'] ?? '')
              .toString();
      _companyDescription =
          (company?['description'] ?? company?['about'] ?? '').toString();
    });
    _precacheBootstrapImages();
    return true;
  }

  Future<void> _precacheBootstrapImages() async {
    if (!mounted) return;
    final urls = <String>{
      ..._bannerImages.where((e) => e.isNotEmpty),
      ..._categories.map((e) => e['image'] ?? '').where((e) => e.isNotEmpty),
      ..._topProducts.map((e) => e['image'] ?? '').where((e) => e.isNotEmpty),
      ..._deals.map((e) => e['image'] ?? '').where((e) => e.isNotEmpty),
    }.take(24);
    for (final url in urls) {
      unawaited(
        precacheImage(
          NetworkImage(url),
          context,
          onError: (Object _, StackTrace? __) {},
        ),
      );
    }
  }

  Future<bool> _loadBootstrapFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKeyBootstrapCache);
      if (raw == null || raw.isEmpty) return false;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final data = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : decoded;
      return _applyBootstrapData(data);
    } catch (_) {
      return false;
    }
  }

  Future<void> _saveBootstrapCache(Map<String, dynamic> payload) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKeyBootstrapCache, jsonEncode(payload));
      await prefs.setInt(_prefsKeyBootstrapCacheTs, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  Future<bool> _loadBootstrapFromAdmin() async {
    try {
      final uri = Uri.parse('$_apiBaseUrl/api/mobile/bootstrap');
      final response = await http
          .get(uri, headers: _apiHeaders())
          .timeout(const Duration(seconds: 12));
      if (response.statusCode < 200 || response.statusCode >= 300) return false;

      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final data = payload['data'] as Map<String, dynamic>?;
      if (data == null) return false;
      final applied = _applyBootstrapData(data);
      if (applied) {
        unawaited(_saveBootstrapCache({'data': data}));
      }
      return applied;
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    _bannerController = PageController();
    _startSplashFlow();
    _loadPersistedProfileData();
    _loadBootstrapGate();
  }

  void _startSplashFlow() {
    _splashTimer?.cancel();
    _splashTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      _splashMinElapsed = true;
      _updateSplashVisibility();
    });
  }

  void _updateSplashVisibility() {
    final next = !(_splashMinElapsed && _bootstrapCompleted);
    if (_showSplash == next) return;
    setState(() => _showSplash = next);
  }

  Future<void> _loadBootstrapGate() async {
    if (!mounted) return;
    final hasCached = await _loadBootstrapFromCache();
    if (!mounted) return;
    setState(() {
      _isBootstrapLoading = true;
      _bootstrapError = null;
      if (hasCached) {
        _bootstrapReady = true;
        _bootstrapCompleted = true;
      }
    });
    if (hasCached) {
      _updateSplashVisibility();
    }
    final ok = await _loadBootstrapFromAdmin();
    if (!mounted) return;
    setState(() {
      _isBootstrapLoading = false;
      _bootstrapReady = ok || hasCached;
      _bootstrapCompleted = true;
      _bootstrapError = (ok || hasCached)
          ? null
          : '??? ??????????? ? ????????? ??? ?????? ??????????';
    });
    _updateSplashVisibility();
  }


  Future<void> _syncAuthorizedData() async {
    if (_customerId == null) return;
    await Future.wait([
      _loadProfileFromApi(_customerId!),
      _loadBonusFromApi(_customerId!),
      _loadAddressesFromApi(_customerId!),
      _loadOrdersFromApi(_customerId!),
    ]);
    _persistProfileData();
  }

  Future<void> _refreshProfilePageData() async {
    if (!_isAuthorized || _customerId == null) return;
    switch (_profilePage) {
      case _ProfilePage.addresses:
        await _loadAddressesFromApi(_customerId!);
        break;
      case _ProfilePage.orders:
      case _ProfilePage.orderDetails:
        await _loadOrdersFromApi(_customerId!);
        break;
      case _ProfilePage.bonuses:
        await _loadBonusFromApi(_customerId!);
        break;
      case _ProfilePage.settings:
      case _ProfilePage.main:
        await _loadProfileFromApi(_customerId!);
        break;
    }
    await _persistProfileData();
  }

  Future<void> _loadProfileFromApi(int customerId) async {
    try {
      final response = await http
          .get(
            _apiUri('/api/public/customers/$customerId/profile'),
            headers: _apiHeaders(),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode < 200 || response.statusCode >= 300) return;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final item = body['item'] as Map<String, dynamic>?;
      if (item == null || !mounted) return;
      final bonusFromApi = _extractBonusPoints(item);
      setState(() {
        _userFullName = (item['name'] ?? '').toString();
        _userPhone = (item['phone'] ?? '').toString();
        if (bonusFromApi != null) {
          _bonusPoints = bonusFromApi;
        }
      });
    } catch (_) {}
  }

  int? _extractBonusPoints(Map<String, dynamic> item) {
    const keys = [
      'bonus_balance',
      'bonusPoints',
      'bonus_points',
      'bonuses',
      'bonus',
      'points',
      'loyalty_points',
    ];
    for (final key in keys) {
      final raw = item[key];
      if (raw is int) return raw;
      final parsed = int.tryParse(raw?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return null;
  }

  Future<void> _loadBonusFromApi(int customerId) async {
    try {
      final response = await http
          .get(
            _apiUri('/api/public/customers/$customerId/bonus'),
            headers: _apiHeaders(),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode < 200 || response.statusCode >= 300) return;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final item = body['item'] as Map<String, dynamic>?;
      if (item == null) return;
      final raw = item['balance'];
      final balance = raw is int ? raw : int.tryParse(raw?.toString() ?? '');
      if (balance == null || !mounted) return;
      setState(() => _bonusPoints = balance);
    } catch (_) {}
  }

  Future<void> _loadAddressesFromApi(int customerId) async {
    try {
      final response = await http
          .get(
            _apiUri('/api/public/customers/$customerId/addresses'),
            headers: _apiHeaders(),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode < 200 || response.statusCode >= 300) return;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final items = (body['items'] as List<dynamic>? ??
              body['data'] as List<dynamic>? ??
              const []);
      final nextAddressMap = <String, int>{};
      final next = items
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .map((row) {
            final idRaw = row['id'] ?? row['address_id'] ?? row['addressId'];
            final id = idRaw is int ? idRaw : int.tryParse(idRaw?.toString() ?? '');
            final label = (row['label'] ?? row['name'] ?? '').toString().trim();
            final line = (row['addressLine'] ??
                    row['address_line'] ??
                    row['address'] ??
                    '')
                .toString()
                .trim();
            final comment = (row['comment'] ?? row['note'] ?? '').toString().trim();
            if (label.isEmpty && line.isEmpty) return '';
            final formatted =
                comment.isEmpty ? '$label: $line' : '$label: $line ($comment)';
            if (id != null) {
              nextAddressMap[formatted] = id;
            }
            return formatted;
          })
          .where((e) => e.trim().isNotEmpty)
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _userAddresses
          ..clear()
          ..addAll(next);
        _addressIdByValue
          ..clear()
          ..addAll(nextAddressMap);
      });
    } catch (_) {}
  }

  Future<void> _loadOrdersFromApi(int customerId) async {
    try {
      final response = await http
          .get(
            _apiUri('/api/public/customers/$customerId/orders'),
            headers: _apiHeaders(),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode < 200 || response.statusCode >= 300) return;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final items = (body['items'] as List<dynamic>? ?? const []);
      final nextActive = <Map<String, String>>[];
      final nextHistory = <Map<String, String>>[];
      for (final raw in items.whereType<Map>()) {
        final row = Map<String, dynamic>.from(raw);
        final canceledAt = (row['canceled_at'] ?? '').toString().trim();
        final status = canceledAt.isNotEmpty
            ? 'canceled'
            : (row['status'] ?? '').toString();
        final createdAt = (row['created_at'] ?? '').toString();
        final dt = DateTime.tryParse(createdAt)?.toLocal();
        final listItems = (row['items'] as List<dynamic>? ?? const []);
        final totalRaw = row['total_amount'];
        final total = totalRaw is num
            ? totalRaw.toInt()
            : int.tryParse(totalRaw?.toString() ?? '0') ?? 0;
        final courier = _extractCourier(row);
        final mapped = <String, String>{
          'number': '#${row['id'] ?? '-'}',
          'status': status,
          'total': _formatMoney(total),
          'date': dt != null ? _formatOrderDate(dt) : '-',
          'items_count': listItems.length.toString(),
          if ((courier['name'] ?? '').isNotEmpty) 'courier_name': courier['name']!,
          if ((courier['phone'] ?? '').isNotEmpty) 'courier_phone': courier['phone']!,
          if ((courier['car_number'] ?? '').isNotEmpty)
            'courier_car_number': courier['car_number']!,
        };
        if (_isActiveOrderStatus(status)) {
          nextActive.add(mapped);
        } else {
          nextHistory.add(mapped);
        }
      }
      if (!mounted) return;
      setState(() {
        _activeOrders
          ..clear()
          ..addAll(nextActive);
        _orderHistory
          ..clear()
          ..addAll(nextHistory);
        if (_openedOrder != null) {
          final all = [...nextActive, ...nextHistory];
          final currentNumber = _openedOrder!['number'] ?? '';
          final latest = all.firstWhere(
            (o) => (o['number'] ?? '') == currentNumber,
            orElse: () => _openedOrder!,
          );
          _openedOrder = Map<String, String>.from(latest);
        }
      });
    } catch (_) {}
  }

  Map<String, String> _extractCourier(Map<String, dynamic> orderRow) {
    final courierRaw = orderRow['courier'];
    final courier = courierRaw is Map
        ? <String, dynamic>{...Map<String, dynamic>.from(courierRaw)}
        : <String, dynamic>{};
    courier.putIfAbsent('courier_name', () => orderRow['courier_name']);
    courier.putIfAbsent('courier_phone', () => orderRow['courier_phone']);
    courier.putIfAbsent(
      'courier_car_number',
      () => orderRow['courier_car_number'],
    );
    String pick(List<String> keys) {
      for (final key in keys) {
        final value = (courier[key] ?? '').toString().trim();
        if (value.isNotEmpty && value.toLowerCase() != 'null') return value;
      }
      return '';
    }

    final name = pick(['courier_name', 'name', 'full_name']);
    final phone = pick(['courier_phone', 'phone', 'phone_number']);
    final car = pick(['courier_car_number', 'car_number', 'car']);
    return {
      if (name.isNotEmpty) 'name': name,
      if (phone.isNotEmpty) 'phone': phone,
      if (car.isNotEmpty) 'car_number': car,
    };
  }

  void _syncOrdersAutoRefresh() {
    final shouldRun =
        _isAuthorized &&
        _customerId != null &&
        _selectedIndex == 2 &&
        (_profilePage == _ProfilePage.orders ||
            _profilePage == _ProfilePage.orderDetails);
    if (!shouldRun) {
      _ordersRefreshTimer?.cancel();
      _ordersRefreshTimer = null;
      return;
    }
    _ordersRefreshTimer ??= Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted || _customerId == null) return;
      unawaited(_loadOrdersFromApi(_customerId!));
    });
    unawaited(_loadOrdersFromApi(_customerId!));
  }

  void _setProfilePage(_ProfilePage page) {
    setState(() {
      _profilePage = page;
    });
    _syncOrdersAutoRefresh();
  }

  bool _isActiveOrderStatus(String raw) {
    final status = raw.trim().toLowerCase();
    return status == 'paid' || status == 'accepted' || status == 'in_delivery';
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
        onError: (Object _, StackTrace? _) {},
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

    if (_showSplash) {
      return _buildSplashScreen();
    }

    if (!_bootstrapReady) {
      return Scaffold(
        backgroundColor: const Color(0xFF8C0F16),
        body: SafeArea(
          child: Center(
            child: _buildNoInternetCard(contentWidth),
          ),
        ),
      );
    }

    Widget page = _buildTabsContent(contentWidth);

    if (_showRegister == true) {
      page = _buildRegisterContent(contentWidth);
    } else if (_showAuth == true) {
      page = _buildProfileLoginContent(contentWidth);
    }

    if (_showCart) {
      page = _buildCartContent(contentWidth);
    }

    if (_showCheckout) {
      page = _buildCheckoutContent(contentWidth);
    }

    if (_selectedProduct != null) {
      page = _buildProductDetail(_selectedProduct!);
      page = MediaQuery.removePadding(
        context: context,
        removeTop: true,
        child: page,
      );
    }

    final isAtRoot =
        _selectedIndex == 0 &&
        _selectedCategoryTitle == null &&
        _selectedProduct == null &&
        _showCart != true &&
        _showCheckout != true &&
        _showAuth != true &&
        _showRegister != true &&
        _profilePage == _ProfilePage.main;

    return PopScope(
      canPop: isAtRoot,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;

        if (_showRegister == true) {
          setState(() {
            _showRegister = false;
            _showAuth = true;
            _authError = null;
          });
          return;
        }

        if (_showAuth == true) {
          setState(() {
            _showAuth = false;
            _authOpenedFromCheckout = false;
            _authError = null;
          });
          return;
        }

        if (_selectedProduct != null) {
          setState(() {
            _selectedProduct = null;
            _isImageFullscreen = false;
          });
          return;
        }

        if (_showCheckout == true) {
          setState(() {
            _showCheckout = false;
            _showCart = true;
            _isCheckoutSubmitting = false;
          });
          return;
        }

        if (_showCart == true) {
          setState(() {
            _showCart = false;
          });
          return;
        }

        if (_selectedIndex == 2 && _profilePage != _ProfilePage.main) {
          setState(() {
            _profilePage = _ProfilePage.main;
          });
          _syncOrdersAutoRefresh();
          return;
        }

        if (_selectedIndex == 1 && _selectedCategoryTitle != null) {
          setState(() {
            _selectedCategoryTitle = null;
          });
          return;
        }

        if (_selectedIndex != 0) {
          setState(() {
            _selectedIndex = 0;
          });
          _syncOrdersAutoRefresh();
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
                    _showCheckout != true &&
                    _showAuth != true &&
                    _showRegister != true)
                ? SafeArea(
                    top: false,
                    child: _BottomNavBar(
                      selectedIndex: _selectedIndex,
                      onSelect: _onTabSelected,
                      homeLabel: _t('home'),
                      categoriesLabel: _t('categories'),
                      profileLabel: _t('profile'),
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
      onLogoTap: _showAboutCompanyDialog,
      onCartTap: _openCart,
      hasCartItems: _cartItems.isNotEmpty,
    );
  }

  Widget _buildNoInternetCard(double contentWidth) {
    return SizedBox(
      width: contentWidth,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F3F1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  color: const Color(0x1F8C0F16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.wifi_off_rounded,
                  size: 38,
                  color: Color(0xFF8C0F16),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _tr('Интернет недоступен', 'Internet mavjud emas'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF8C0F16),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _bootstrapError ??
                    _tr(
                      'Проверьте подключение и повторите попытку.',
                      'Internetni tekshirib, qayta urinib ko\'ring.',
                    ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xCC8C0F16),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: _isBootstrapLoading ? null : _loadBootstrapGate,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6FB833),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFF9ACD73),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  icon: _isBootstrapLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Icon(Icons.refresh_rounded),
                  label: Text(
                    _isBootstrapLoading
                        ? _tr('Проверка...', 'Tekshirilmoqda...')
                        : _tr('Повторить', 'Qayta urinish'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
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

  Widget _buildSplashScreen() {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF8C0F16), Color(0xFF6FB833)],
          ),
        ),
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.96, end: 1.04),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeInOut,
            builder: (context, scale, child) {
              return Transform.scale(
                scale: scale,
                child: child,
              );
            },
            onEnd: () {
              if (!mounted || !_showSplash) return;
              setState(() {});
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/icons/logo_v3.png',
                  width: 220,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 18),
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
      _showCheckout = false;
    });
    _syncOrdersAutoRefresh();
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
    final categories = _localizedCategories;
    final topProducts = _localizedTopProducts;
    final deals = _localizedDeals;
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
            child: RefreshIndicator(
              onRefresh: _loadBootstrapGate,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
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
                            _t('categories'),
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
                              itemCount: categories.length,
                              padding: const EdgeInsets.only(right: 24),
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: gap),
                              itemBuilder: (context, index) {
                                final item = categories[index];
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
                          _buildSectionHeader(_t('top_products')),
                          const SizedBox(height: 14),
                          SizedBox(
                            height: productListHeight,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: topProducts.length,
                              padding: const EdgeInsets.only(right: 24),
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: gap),
                              itemBuilder: (context, index) {
                                final item = topProducts[index];
                                return _ProductCard(
                                  width: productItemWidth,
                                  title: item['title']!,
                                  subtitle: item['subtitle']!,
                                  price: item['price']!,
                                oldPrice: item['old_price_display'] ?? '',
                                discountLabel: _tr('Скидка', 'Chegirma'),
                                addLabel: _t('add'),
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
                          _buildSectionHeader(_t('deals')),
                          const SizedBox(height: 14),
                          SizedBox(
                            height: productListHeight,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: deals.length,
                              padding: const EdgeInsets.only(right: 24),
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: gap),
                              itemBuilder: (context, index) {
                                final item = deals[index];
                                return _ProductCard(
                                  width: productItemWidth,
                                  title: item['title']!,
                                  subtitle: item['subtitle']!,
                                  price: item['price']!,
                                oldPrice: item['old_price_display'] ?? '',
                                discountLabel: _tr('Скидка', 'Chegirma'),
                                addLabel: _t('add'),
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
    final allItems = _categoryProducts
        .map((e) => _localizedProduct(Map<String, String>.from(e)))
        .toList(growable: false);
    final query = _productsSearchController.text.trim().toLowerCase();
    final items = query.isEmpty
        ? allItems
        : allItems.where((item) {
            final text =
                '${item['title'] ?? ''} ${item['subtitle'] ?? ''}'.toLowerCase();
            return text.contains(query);
          }).toList(growable: false);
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
                    _SearchField(
                      hint: _t('search'),
                      controller: _productsSearchController,
                      onChanged: (_) => setState(() {}),
                    ),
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
                child: _isCategoryLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      )
                    : RefreshIndicator(
                        onRefresh: () async {
                          if (_selectedCategoryTitle == null) return;
                          await _loadCategoryProducts(_selectedCategoryTitle!);
                        },
                        child: items.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.only(bottom: 140),
                                children: [
                                  const SizedBox(height: 80),
                                  Center(
                                    child: Text(
                                      _t('no_results'),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : GridView.builder(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.only(bottom: 140),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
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
                                    oldPrice: item['old_price_display'] ?? '',
                                    discountLabel: _tr('Скидка', 'Chegirma'),
                                    addLabel: _t('add'),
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
        ),
      ],
    );
  }

  Widget _buildCategoriesContent(double contentWidth) {
    final allCategories = _localizedCategories;
    final query = _categoriesSearchController.text.trim().toLowerCase();
    final categories = query.isEmpty
        ? allCategories
        : allCategories
            .where((item) => (item['title'] ?? '').toLowerCase().contains(query))
            .toList(growable: false);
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
                      title: _t('categories'),
                      onLogoTap: _showAboutCompanyDialog,
                      onCartTap: _openCart,
                      hasCartItems: _cartItems.isNotEmpty,
                    ),
                    const SizedBox(height: 14),
                    _SearchField(
                      hint: _t('search'),
                      controller: _categoriesSearchController,
                      onChanged: (_) => setState(() {}),
                    ),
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
                child: RefreshIndicator(
                  onRefresh: _loadBootstrapGate,
                  child: categories.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 140),
                          children: [
                            const SizedBox(height: 80),
                            Center(
                              child: Text(
                                _t('no_results'),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        )
                      : GridView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 140),
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: crossAxisCount,
                            crossAxisSpacing: gap,
                            mainAxisSpacing: 16,
                            childAspectRatio: itemWidth / itemHeight,
                          ),
                          itemCount: categories.length,
                          itemBuilder: (context, index) {
                            final item = categories[index];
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
                  title: _t('cart'),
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
                            ? Center(
                                child: Text(
                                  _tr('Корзина пуста', 'Savat bo\'sh'),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.only(bottom: 16),
                                itemCount: _cartItems.length,
                                separatorBuilder: (_, index) => Container(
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
                              label: _tr('Товары', 'Mahsulotlar'),
                              value: _formatMoney(goodsTotal),
                            ),
                            const Divider(height: 18, color: Color(0xFFE8E1DE)),
                            _CartTotalRow(
                              label: _tr('Доставка', 'Yetkazib berish'),
                              value: _formatMoney(delivery),
                            ),
                            const Divider(height: 22, color: Color(0xFFE8E1DE)),
                            _CartTotalRow(
                              label: _tr('Общая сумма', 'Umumiy summa'),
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
                          Expanded(
                            child: Text(
                              _tr('Выбрать всё', 'Hammasini tanlash'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14),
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
                                      _openCheckout();
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF6FB833),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 24),
                              ),
                              child: Text(_t('checkout')),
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
    _persistProfileData();
  }

  void _openCheckout() {
    final selectedItems = _cartItems
        .where((item) => item['selected'] == true)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (selectedItems.isEmpty) return;
    setState(() {
      _checkoutItems = selectedItems;
      _checkoutOrderType = _CheckoutOrderType.delivery;
      _checkoutPaymentMethod = _CheckoutPaymentMethod.card;
      _checkoutUseBonus = false;
      _checkoutBonusController.clear();
      _checkoutCommentController.clear();
      _checkoutAddress = _userAddresses.isNotEmpty ? _userAddresses.first : null;
      _checkoutPickupPoint = null;
      _showCheckout = true;
      _showCart = false;
    });
  }

  Widget _buildCheckoutContent(double contentWidth) {
    final subtotal = _checkoutItems.fold<int>(
      0,
      (sum, item) => sum + ((item['price'] as int) * (item['qty'] as int)),
    );
    final delivery = _checkoutOrderType == _CheckoutOrderType.delivery &&
            _checkoutItems.isNotEmpty
        ? 10000
        : 0;
    final bonusInput = int.tryParse(_checkoutBonusController.text) ?? 0;
    final bonusAvailable = _bonusPoints;
    final bonusApplied = _checkoutUseBonus
        ? bonusInput.clamp(0, bonusAvailable).clamp(0, subtotal)
        : 0;
    final total = subtotal + delivery - bonusApplied;
    final hasPlace = _checkoutOrderType == _CheckoutOrderType.delivery
        ? ((_checkoutAddress ?? '').trim().isNotEmpty)
        : ((_checkoutPickupPoint ?? '').trim().isNotEmpty);
    final canConfirm = _checkoutItems.isNotEmpty && hasPlace && !_isCheckoutSubmitting;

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
                  title: _tr('Оформление', 'Buyurtma rasmiylashtirish'),
                  onBack: () => setState(() => _showCheckout = false),
                  onClear: () {},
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
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: EdgeInsets.zero,
                        children: [
                          _checkoutCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _tr('Тип заказа', 'Buyurtma turi'),
                                  style: TextStyle(
                                    color: Color(0xFF8C0F16),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _checkoutSegmentButton(
                                        label: _tr('Доставка', 'Yetkazib berish'),
                                        selected: _checkoutOrderType ==
                                            _CheckoutOrderType.delivery,
                                        onTap: () => setState(() {
                                          _checkoutOrderType =
                                              _CheckoutOrderType.delivery;
                                        }),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _checkoutSegmentButton(
                                        label: _tr('Самовывоз', 'Olib ketish'),
                                        selected: _checkoutOrderType ==
                                            _CheckoutOrderType.pickup,
                                        onTap: () => setState(() {
                                          _checkoutOrderType =
                                              _CheckoutOrderType.pickup;
                                        }),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                _checkoutSelectTile(
                                  label: _checkoutOrderType ==
                                          _CheckoutOrderType.delivery
                                      ? (_checkoutAddress?.isNotEmpty == true
                                          ? _addressTitle(_checkoutAddress!)
                                          : _tr(
                                              'Выберите адрес доставки',
                                              'Yetkazish manzilini tanlang',
                                            ))
                                      : (_checkoutPickupPoint?.isNotEmpty == true
                                          ? _checkoutPickupPoint!
                                          : _tr(
                                              'Выберите пункт самовывоза',
                                              'Olib ketish nuqtasini tanlang',
                                            )),
                                  onTap: _checkoutOrderType ==
                                          _CheckoutOrderType.delivery
                                      ? _selectCheckoutAddress
                                      : _selectCheckoutPickup,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          _checkoutCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _tr('Способ оплаты', 'To\'lov usuli'),
                                  style: TextStyle(
                                    color: Color(0xFF8C0F16),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _checkoutSegmentButton(
                                        label: _tr('Картой', 'Karta'),
                                        selected: _checkoutPaymentMethod ==
                                            _CheckoutPaymentMethod.card,
                                        onTap: () => setState(() {
                                          _checkoutPaymentMethod =
                                              _CheckoutPaymentMethod.card;
                                        }),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _checkoutSegmentButton(
                                        label: _tr('Наличными', 'Naqd'),
                                        selected: _checkoutPaymentMethod ==
                                            _CheckoutPaymentMethod.cash,
                                        onTap: () => setState(() {
                                          _checkoutPaymentMethod =
                                              _CheckoutPaymentMethod.cash;
                                        }),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                SwitchListTile(
                                  value: _checkoutUseBonus,
                                  activeThumbColor: const Color(0xFF6FB833),
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    _tr('Использовать бонусы', 'Bonuslardan foydalanish'),
                                    style: TextStyle(
                                      color: Color(0xFF8C0F16),
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  onChanged: (v) {
                                    setState(() {
                                      _checkoutUseBonus = v;
                                      if (!v) _checkoutBonusController.clear();
                                    });
                                  },
                                ),
                                if (_checkoutUseBonus) ...[
                                  const SizedBox(height: 6),
                                  _checkoutInput(
                                    controller: _checkoutBonusController,
                                    hint: _tr(
                                      'Сумма бонусов (доступно $_bonusPoints)',
                                      'Bonus summasi (mavjud $_bonusPoints)',
                                    ),
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Text(
                                  _tr('Комментарий к заказу', 'Buyurtmaga izoh'),
                                  style: TextStyle(
                                    color: Color(0xFF8C0F16),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _checkoutInput(
                                  controller: _checkoutCommentController,
                                  hint: _tr('Комментарий', 'Izoh'),
                                  minLines: 3,
                                  maxLines: 5,
                                ),
                              ],
                            ),
                          ),
                        ],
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
                            label: _tr('Товары', 'Mahsulotlar'),
                            value: _formatMoney(subtotal),
                          ),
                          if (_checkoutOrderType == _CheckoutOrderType.delivery) ...[
                            const Divider(height: 18, color: Color(0xFFE8E1DE)),
                            _CartTotalRow(
                              label: _tr('Доставка', 'Yetkazib berish'),
                              value: _formatMoney(delivery),
                            ),
                          ],
                          if (_checkoutUseBonus) ...[
                            const Divider(height: 18, color: Color(0xFFE8E1DE)),
                            _CartTotalRow(
                              label: _tr('Скидка бонусами', 'Bonus chegirma'),
                              value: '-${_formatMoney(bonusApplied)}',
                            ),
                          ],
                          const Divider(height: 22, color: Color(0xFFE8E1DE)),
                          _CartTotalRow(
                            label: _tr('Итого', 'Jami'),
                            value: _formatMoney(total),
                            isBold: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: canConfirm ? _confirmCheckoutOrder : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6FB833),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          _isCheckoutSubmitting
                              ? _tr('Оформляем...', 'Rasmiylashtirilmoqda...')
                              : _tr('Подтвердить заказ', 'Buyurtmani tasdiqlash'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _checkoutCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F3F1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }

  Widget _checkoutSegmentButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 42,
      child: Material(
        color: selected ? const Color(0xFF6FB833) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF8C0F16),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _checkoutSelectTile({
    required String label,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 46,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF8C0F16),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF8C0F16),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _checkoutInput({
    required TextEditingController controller,
    required String hint,
    TextInputType? keyboardType,
    int minLines = 1,
    int maxLines = 1,
    ValueChanged<String>? onChanged,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: TextField(
          controller: controller,
          keyboardType: keyboardType,
          minLines: minLines,
          maxLines: maxLines,
          onChanged: onChanged,
          style: const TextStyle(
            color: Color(0xFF8C0F16),
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: hint,
            hintStyle: const TextStyle(
              color: Color(0x998C0F16),
              fontWeight: FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _selectCheckoutAddress() async {
    final displayOptions = _userAddresses.map(_addressTitle).toList();
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (context) {
        return _SimplePickerSheet(
          title: _tr('Адрес доставки', 'Yetkazish manzili'),
          options: displayOptions,
          emptyLabel: _tr('Адресов пока нет', 'Hozircha manzillar yo\'q'),
          addLabel: _tr('Добавить адрес', 'Manzil qo\'shish'),
          onAddTap: () async {
            Navigator.pop(context);
            await _showAddAddressDialog();
          },
        );
      },
    );
    if (selected == null || selected.isEmpty) return;
    final selectedRaw = _userAddresses.firstWhere(
      (item) => _addressTitle(item) == selected,
      orElse: () => selected,
    );
    setState(() => _checkoutAddress = selectedRaw);
  }

  Future<void> _selectCheckoutPickup() async {
    final pickupOptions = _pickupPoints;
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (context) {
        return _SimplePickerSheet(
          title: _tr('Пункт самовывоза', 'Olib ketish nuqtasi'),
          options: pickupOptions,
          emptyLabel: _tr(
            'Нет пунктов самовывоза',
            'Olib ketish nuqtalari yo\'q',
          ),
        );
      },
    );
    if (selected == null || selected.isEmpty) return;
    setState(() => _checkoutPickupPoint = selected);
  }

  Future<void> _confirmCheckoutOrder() async {
    if (_isCheckoutSubmitting) return;
    setState(() => _isCheckoutSubmitting = true);
    final selectedTitles = _checkoutItems
        .map((e) => (e['title'] as String?) ?? '')
        .where((e) => e.isNotEmpty)
        .toSet();
    final goodsTotal = _checkoutItems.fold<int>(
      0,
      (sum, item) => sum + ((item['price'] as int) * (item['qty'] as int)),
    );
    final delivery = _checkoutOrderType == _CheckoutOrderType.delivery ? 10000 : 0;
    final bonusInput = int.tryParse(_checkoutBonusController.text) ?? 0;
    final bonusApplied = _checkoutUseBonus
        ? bonusInput.clamp(0, _bonusPoints).clamp(0, goodsTotal)
        : 0;
    final total = goodsTotal + delivery - bonusApplied;

    int? createdOrderId;
    if (_customerId != null) {
      createdOrderId = await _createOrderApi(
        customerId: _customerId!,
        customerName: _userFullName,
        customerPhone: _normalizePhone(_userPhone),
        bonusUsed: bonusApplied,
      );
    }
    if (!mounted) return;

    final orderNumber = createdOrderId != null
        ? '#$createdOrderId'
        : '#${1500 + _activeOrders.length + _orderHistory.length + 1}';
    setState(() {
      _activeOrders.insert(0, {
        'number': orderNumber,
        'status': 'paid',
        'total': _formatMoney(total),
        'date': _formatOrderDate(DateTime.now()),
        'items_count': _checkoutItems.length.toString(),
      });

      if (_customerId == null) {
        final earned = goodsTotal ~/ 100;
        _bonusPoints = (_bonusPoints - bonusApplied).clamp(0, 1 << 30) + earned;
        if (bonusApplied > 0) {
          _bonusHistory.insert(0, {
            'title': '${_t('bonus_spent_order')} $orderNumber',
            'points': '-$bonusApplied',
            'positive': false,
          });
        }
        if (earned > 0) {
          _bonusHistory.insert(0, {
            'title': '${_t('bonus_earned_order')} $orderNumber',
            'points': '+$earned',
            'positive': true,
          });
        }
      }

      _cartItems.removeWhere((item) {
        final title = (item['title'] as String?) ?? '';
        return selectedTitles.contains(title) && item['selected'] == true;
      });
      _checkoutItems = [];
      _showCheckout = false;
      _showCart = false;
      _isCheckoutSubmitting = false;
    });
    if (_customerId != null) {
      await _loadOrdersFromApi(_customerId!);
      await _loadBonusFromApi(_customerId!);
    }
    _persistProfileData();
    _showCheckoutSuccessDialog(orderNumber);
  }

  Future<void> _showCheckoutSuccessDialog(String orderNumber) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFFF7F3F1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            _t('order_success_title'),
            style: const TextStyle(
              color: Color(0xFF8C0F16),
              fontWeight: FontWeight.w700,
              fontSize: 20,
            ),
          ),
          content: Text(
            '${_t('order_success_subtitle')} $orderNumber',
            style: const TextStyle(
              color: Color(0xFF8C0F16),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  if (!mounted) return;
                  setState(() {
                    _selectedIndex = 2;
                    _showCart = false;
                    _showCheckout = false;
                  });
                  _setProfilePage(_ProfilePage.orders);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6FB833),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(_t('to_orders')),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  if (!mounted) return;
                  setState(() {
                    _selectedIndex = 0;
                    _showCart = false;
                    _showCheckout = false;
                  });
                  _setProfilePage(_ProfilePage.main);
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF8C0F16)),
                  foregroundColor: const Color(0xFF8C0F16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(_t('to_home')),
              ),
            ),
          ],
        );
      },
    );
  }

  String _addressTitle(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return _tr('Адрес', 'Manzil');
    if (RegExp(r'^\?+$').hasMatch(value)) return _tr('Адрес', 'Manzil');
    final idx = value.indexOf(':');
    if (idx <= 0) return value;
    return value.substring(0, idx).trim();
  }

  String _addressDetails(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return '';
    if (RegExp(r'^\?+$').hasMatch(value)) return '';
    final idx = value.indexOf(':');
    if (idx < 0 || idx + 1 >= value.length) return value;
    return value.substring(idx + 1).trim();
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
    final sumLabel = _isUz ? "so'm" : 'сум';
    return '${buf.toString()} $sumLabel';
  }

  String _formatOrderDate(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final year = dt.year.toString();
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$day.$month.$year $hour:$minute';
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
        'title_ru': product['title_ru'] ?? product['title'] ?? '',
        'title_uz': product['title_uz'] ?? product['title'] ?? '',
        'subtitle': _selectedCategoryTitle ?? _t('product'),
        'price': _parsePrice(product['price'] ?? '0'),
        'product_id': int.tryParse(product['id'] ?? '') ?? 0,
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
      _productsSearchController.clear();
      _categoryProducts.clear();
      _isCategoryLoading = true;
      _showCart = false;
      _showCheckout = false;
      _showAuth = false;
      _showRegister = false;
    });
    unawaited(_loadCategoryProducts(title));
  }

  Future<void> _loadCategoryProducts(String title) async {
    final category = _categories.firstWhere(
      (item) =>
          _localText(item, 'title') == title ||
          (item['title'] ?? '') == title ||
          (item['title_ru'] ?? '') == title ||
          (item['title_uz'] ?? '') == title,
      orElse: () => <String, String>{},
    );
    final categoryId = category['id'] ?? '';
    if (categoryId.isEmpty) {
      if (!mounted) return;
      setState(() => _isCategoryLoading = false);
      return;
    }
    final cached = _categoryProductsCache[categoryId];
    if (cached != null && cached.isNotEmpty) {
      if (!mounted) return;
      setState(() {
        _categoryProducts
          ..clear()
          ..addAll(cached);
        _isCategoryLoading = false;
      });
    }

    try {
      final response = await http
          .get(
            _apiUri('/api/public/categories/$categoryId/products'),
            headers: _apiHeaders(),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (!mounted) return;
        setState(() => _isCategoryLoading = false);
        return;
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final items = (body['items'] as List<dynamic>? ?? const []);
      final categoryTitleRuById = <String, String>{categoryId: category['title_ru'] ?? title};
      final categoryTitleUzById = <String, String>{categoryId: category['title_uz'] ?? title};
      final parsed = items
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((row) => (row['is_active'] ?? 1) == 1)
          .map(
            (row) => _parseProductRow(
              row,
              categoryTitleRuById: categoryTitleRuById,
              categoryTitleUzById: categoryTitleUzById,
              fallbackCategoryRu: title,
              fallbackCategoryUz: title,
            ),
          )
          .where((row) => (row['title_ru'] ?? '').isNotEmpty)
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _categoryProducts
          ..clear()
          ..addAll(parsed);
        _isCategoryLoading = false;
      });
      _categoryProductsCache[categoryId] = List<Map<String, String>>.from(parsed);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isCategoryLoading = false);
    }
  }

  void _openProduct(Map<String, String> product) {
    setState(() {
      _selectedProduct = product;
      _detailPage = 0;
      _isImageFullscreen = false;
      _showCart = false;
      _showCheckout = false;
      _showAuth = false;
      _showRegister = false;
    });
  }

  void _openCart() {
    setState(() {
      _showCart = true;
      _showAuth = false;
      _showRegister = false;
      _showCheckout = false;
      _selectedProduct = null;
    });
  }

  void _openRegisterForCheckout() {
    setState(() {
      _showRegister = true;
      _showAuth = false;
      _showCart = false;
      _showCheckout = false;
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
      final phone = _normalizePhone(_phoneController.text.trim());
      final password = _passwordController.text;

      if (!_isValidPhone(phone)) {
        setDialogState(
          () => localError = _tr('Проверьте номер телефона', 'Telefon raqamini tekshiring'),
        );
        return;
      }
      if (password.length < 6) {
        setDialogState(
          () => localError = _tr(
            'Пароль должен быть не менее 6 символов',
            'Parol kamida 6 ta belgidan iborat bo\'lishi kerak',
          ),
        );
        return;
      }

      final loginResult = await _loginApi(phone: phone, password: password);
      if (loginResult == null) {
        setDialogState(
          () => localError = _tr('Неверный номер или пароль', 'Telefon yoki parol noto\'g\'ri'),
        );
        return;
      }
      if (!mounted) return;
      setState(() {
        _isAuthorized = true;
        _customerId = loginResult['id'] as int?;
        _userFullName = (loginResult['name'] ?? '').toString();
        _userPhone = (loginResult['phone'] ?? phone).toString();
        _authOpenedFromCheckout = false;
        _authError = null;
      });
      _passwordController.clear();
      await _syncAuthorizedData();
      await _persistProfileData();
      if (!dialogContext.mounted) return;
      Navigator.of(dialogContext).pop();
    }

    Future<void> submitRegisterFromModal(
      BuildContext dialogContext,
      void Function(void Function()) setDialogState,
    ) async {
      final fullName = _registerNameController.text.trim();
      final phone = _normalizePhone(_registerPhoneController.text.trim());
      final password = _registerPasswordController.text;

      if (fullName.isEmpty) {
        setDialogState(() => localError = _tr('Введите имя и фамилию', 'Ism va familiyani kiriting'));
        return;
      }
      if (!_isValidPhone(phone)) {
        setDialogState(
          () => localError = _tr('Проверьте номер телефона', 'Telefon raqamini tekshiring'),
        );
        return;
      }
      if (password.length < 6) {
        setDialogState(
          () => localError = _tr(
            'Пароль должен быть не менее 6 символов',
            'Parol kamida 6 ta belgidan iborat bo\'lishi kerak',
          ),
        );
        return;
      }

      final createdId = await _registerApi(
        name: fullName,
        phone: phone,
        password: password,
      );
      if (createdId == null) {
        setDialogState(
          () => localError = _tr('Не удалось зарегистрироваться', 'Ro\'yxatdan o\'tib bo\'lmadi'),
        );
        return;
      }
      final loginResult = await _loginApi(phone: phone, password: password);
      if (loginResult == null) {
        setDialogState(
          () => localError = _tr(
            'Аккаунт создан, но вход не выполнен',
            'Akkaunt yaratildi, lekin kirish bajarilmadi',
          ),
        );
        return;
      }
      if (!mounted) return;
      setState(() {
        _isAuthorized = true;
        _customerId = (loginResult['id'] as int?) ?? createdId;
        _userFullName = (loginResult['name'] ?? fullName).toString();
        _userPhone = (loginResult['phone'] ?? phone).toString();
        _authOpenedFromCheckout = false;
        _authError = null;
      });
      _registerPasswordController.clear();
      await _syncAuthorizedData();
      await _persistProfileData();
      if (!dialogContext.mounted) return;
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
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                      Text(
                        _tr('Добро пожаловать', 'Xush kelibsiz'),
                        style: TextStyle(
                          color: Color(0xFF8C0F16),
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (!isRegisterModal) ...[
                        const SizedBox(height: 6),
                        Text(
                          _tr('Войдите в свой аккаунт', 'Akkauntingizga kiring'),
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
                              decoration: InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                                hintText: _tr('Имя Фамилия', 'Ism Familiya'),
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
                                  decoration: InputDecoration(
                                    isDense: true,
                                    border: InputBorder.none,
                                    contentPadding: EdgeInsets.zero,
                                    hintText: _tr('Пароль', 'Parol'),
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
                            Text(
                              _tr('Уже есть аккаунт?', 'Akkauntingiz bormi?'),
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
                              child: Text(
                                _tr('Войти', 'Kirish'),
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
                            child: Text(
                              _tr('Создать аккаунт', 'Akkaunt yaratish'),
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

  Future<int?> _registerApi({
    required String name,
    required String phone,
    required String password,
  }) async {
    try {
      final response = await http
          .post(
            _apiUri('/api/public/customers'),
            headers: _apiHeaders(),
            body: jsonEncode({
              'name': name,
              'phone': phone,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final id = body['id'];
      if (id is int) return id;
      return int.tryParse(id?.toString() ?? '');
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> _loginApi({
    required String phone,
    required String password,
  }) async {
    try {
      final response = await http
          .post(
            _apiUri('/api/public/auth/login'),
            headers: _apiHeaders(),
            body: jsonEncode({
              'phone': phone,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final item = body['item'];
      if (item is! Map) return null;
      final data = Map<String, dynamic>.from(item);
      final id = data['id'];
      data['id'] = id is int ? id : int.tryParse(id?.toString() ?? '');
      return data;
    } catch (_) {
      return null;
    }
  }

  Future<int?> _createAddressApi({
    required int customerId,
    required String label,
    required String addressLine,
    required String comment,
    required bool isDefault,
    double? lat,
    double? lng,
  }) async {
    try {
      Future<http.Response> sendRequest({required bool withCoords}) {
        final body = <String, dynamic>{
          'label': label,
          'addressLine': addressLine,
          'comment': comment,
          'isDefault': isDefault,
          if (withCoords && lat != null) 'lat': lat,
          if (withCoords && lng != null) 'lng': lng,
          if (withCoords && lat != null) 'latitude': lat,
          if (withCoords && lng != null) 'longitude': lng,
        };
        return http
          .post(
            _apiUri('/api/public/customers/$customerId/addresses'),
            headers: _apiHeaders(),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 12));
      }

      var response = await sendRequest(withCoords: true);
      if (response.statusCode == 400 && (lat != null || lng != null)) {
        response = await sendRequest(withCoords: false);
      }
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final id = body['id'];
      if (id is int) return id;
      final parsed = int.tryParse(id?.toString() ?? '');
      if (parsed != null) return parsed;
      final item = body['item'];
      if (item is Map) {
        final nestedId = item['id'];
        if (nestedId is int) return nestedId;
        return int.tryParse(nestedId?.toString() ?? '');
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> _updateProfileApi({
    required int customerId,
    required String name,
    required String phone,
  }) async {
    try {
      final response = await http
          .patch(
            _apiUri('/api/public/customers/$customerId/profile'),
            headers: _apiHeaders(),
            body: jsonEncode({
              'name': name,
              'phone': phone,
            }),
          )
          .timeout(const Duration(seconds: 12));
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _deleteAddressApi({
    required int customerId,
    required int addressId,
  }) async {
    try {
      final response = await http
          .delete(
            _apiUri('/api/public/customers/$customerId/addresses/$addressId'),
            headers: _apiHeaders(),
          )
          .timeout(const Duration(seconds: 12));
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _changePasswordApi({
    required int customerId,
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await http
          .patch(
            _apiUri('/api/public/customers/$customerId/password'),
            headers: _apiHeaders(),
            body: jsonEncode({
              'currentPassword': currentPassword,
              'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 12));
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _deleteAccountApi(int customerId) async {
    try {
      final response = await http
          .delete(
            _apiUri('/api/public/customers/$customerId'),
            headers: _apiHeaders(),
          )
          .timeout(const Duration(seconds: 12));
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  Future<int?> _createOrderApi({
    required int customerId,
    required String customerName,
    required String customerPhone,
    required int bonusUsed,
  }) async {
    try {
      final addressRaw =
          _checkoutOrderType == _CheckoutOrderType.delivery
              ? (_checkoutAddress ?? '')
              : (_checkoutPickupPoint ?? '');
      final addressLabel = _addressTitle(addressRaw);
      final addressLine = _addressDetails(addressRaw).isNotEmpty
          ? _addressDetails(addressRaw)
          : addressRaw;
      final addressId = _addressIdByValue[addressRaw];

      final items = _checkoutItems.map((item) {
        final productIdRaw = item['product_id'];
        final productId = productIdRaw is int
            ? productIdRaw
            : int.tryParse(productIdRaw?.toString() ?? '') ?? 0;
        return {
          'productId': productId,
          'titleRu': (item['title_ru'] ?? item['title'] ?? '').toString(),
          'titleUz': (item['title_uz'] ?? item['title'] ?? '').toString(),
          'price': item['price'] as int,
          'quantity': item['qty'] as int,
        };
      }).toList(growable: false);

      final response = await http
          .post(
            _apiUri('/api/public/orders'),
            headers: _apiHeaders(),
            body: jsonEncode({
              'customerId': customerId,
              'customerName': customerName,
              'customerPhone': customerPhone,
              if (addressId != null) 'addressId': addressId,
              'addressLine': addressLine,
              'addressLabel': addressLabel,
              'addressComment': '',
              'comment': _checkoutCommentController.text.trim(),
              'paymentMethod':
                  _checkoutPaymentMethod == _CheckoutPaymentMethod.cash
                      ? 'cash'
                      : 'card',
              'bonusUsed': bonusUsed,
              'items': items,
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final id = body['id'];
      if (id is int) return id;
      return int.tryParse(id?.toString() ?? '');
    } catch (_) {
      return null;
    }
  }

  Future<void> _submitLogin() async {
    final phone = _normalizePhone(_phoneController.text.trim());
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

    final loginResult = await _loginApi(phone: phone, password: password);
    if (loginResult == null) {
      setState(() {
        _authError = _tr('Неверный номер или пароль', 'Telefon yoki parol noto\'g\'ri');
      });
      return;
    }
    setState(() {
      _isAuthorized = true;
      _customerId = loginResult['id'] as int?;
      _userFullName = (loginResult['name'] ?? _userFullName).toString();
      _userPhone = (loginResult['phone'] ?? phone).toString();
      _showAuth = false;
      _showCart = _authOpenedFromCheckout;
      _authOpenedFromCheckout = false;
      _authError = null;
      _obscurePassword = true;
      _passwordController.clear();
    });
    await _syncAuthorizedData();
    _persistProfileData();
  }

  Future<void> _submitRegister() async {
    final fullName = _registerNameController.text.trim();
    final phone = _normalizePhone(_registerPhoneController.text.trim());
    final password = _registerPasswordController.text;

    if (fullName.isEmpty) {
      setState(() {
        _authError = _tr('Введите имя и фамилию', 'Ism va familiyani kiriting');
      });
      return;
    }
    if (!_isValidPhone(phone)) {
      setState(() {
        _authError = _tr('Проверьте номер телефона', 'Telefon raqamini tekshiring');
      });
      return;
    }
    if (password.length < 6) {
      setState(() {
        _authError = _tr(
          'Пароль должен быть не менее 6 символов',
          'Parol kamida 6 ta belgidan iborat bo\'lishi kerak',
        );
      });
      return;
    }

    final createdId = await _registerApi(
      name: fullName,
      phone: phone,
      password: password,
    );
    if (createdId == null) {
      setState(() {
        _authError = _tr('Не удалось зарегистрироваться', 'Ro\'yxatdan o\'tib bo\'lmadi');
      });
      return;
    }
    final loginResult = await _loginApi(phone: phone, password: password);
    if (loginResult == null) {
      setState(() {
        _authError = _tr(
          'Аккаунт создан, но вход не выполнен',
          'Akkaunt yaratildi, lekin kirish bajarilmadi',
        );
      });
      return;
    }
    setState(() {
      _isAuthorized = true;
      _customerId = (loginResult['id'] as int?) ?? createdId;
      _userFullName = (loginResult['name'] ?? fullName).toString();
      _userPhone = (loginResult['phone'] ?? phone).toString();
      _showRegister = false;
      _showCart = _authOpenedFromCheckout;
      _authOpenedFromCheckout = false;
      _authError = null;
      _obscureRegisterPassword = true;
      _registerPasswordController.clear();
    });
    await _syncAuthorizedData();
    _persistProfileData();
  }

  void _logoutAccount() {
    setState(() {
      _isAuthorized = false;
      _customerId = null;
      _showAuth = false;
      _showRegister = false;
      _authError = null;
      _passwordController.clear();
      _registerPasswordController.clear();
      _addressIdByValue.clear();
    });
    _syncOrdersAutoRefresh();
    _persistProfileData();
  }

  void _deleteAccount() {
    setState(() {
      _isAuthorized = false;
      _customerId = null;
      _userFullName = '';
      _userPhone = '+998';
      _showAuth = false;
      _showRegister = false;
      _authError = null;
      _passwordController.clear();
      _registerNameController.clear();
      _registerPhoneController.text = '+998';
      _registerPasswordController.clear();
      _addressIdByValue.clear();
    });
    _syncOrdersAutoRefresh();
    _persistProfileData();
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    _ordersRefreshTimer?.cancel();
    _phoneController.dispose();
    _passwordController.dispose();
    _registerNameController.dispose();
    _registerPhoneController.dispose();
    _registerPasswordController.dispose();
    _checkoutBonusController.dispose();
    _checkoutCommentController.dispose();
    _categoriesSearchController.dispose();
    _productsSearchController.dispose();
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
    final images = _productImages(product);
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
                              _productCategoryTitle(product),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white70,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Expanded(
                              child: SingleChildScrollView(
                                child: Text(
                                  (product['subtitle'] ?? '').trim().isEmpty
                                      ? '-'
                                      : product['subtitle']!,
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
                                                Text(
                                                  _tr('Цена:', 'Narxi:'),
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
                                                label: Text(_t('add')),
                                              ),
                                            ),
                                          ],
                                        )
                                      : Column(
                                          key: const ValueKey('detail_qty'),
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _tr('Цена:', 'Narxi:'),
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
                            _tr('Забыл пароль?', 'Parolni unutdingizmi?'),
                            style: TextStyle(
                              color: Color(0xFF8C0F16),
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          GestureDetector(
                            onTap: _openRegisterForCheckout,
                            child: Text(
                              _tr('Создать аккаунт', 'Akkaunt yaratish'),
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
                      Text(
                        _tr('Добро пожаловать', 'Xush kelibsiz'),
                        style: TextStyle(
                          color: Color(0xFF8C0F16),
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _tr(
                          'Создайте аккаунт в приложении Tomir',
                          'Tomir ilovasida akkaunt yarating',
                        ),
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
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              hintText: _tr('Имя Фамилия', 'Ism Familiya'),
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
                                      decoration: InputDecoration(
                                        isDense: true,
                                        border: InputBorder.none,
                                        contentPadding: EdgeInsets.zero,
                                        hintText: _tr('Пароль', 'Parol'),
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
                          Text(
                            _tr('Уже есть аккаунт?', 'Akkauntingiz bormi?'),
                            style: TextStyle(
                              color: Color(0xFF8C0F16),
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          GestureDetector(
                            onTap: _openLoginFromRegister,
                            child: Text(
                              _tr('Войти', 'Kirish'),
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
                        title: _t('profile'),
                        onLogoTap: _showAboutCompanyDialog,
                        onCartTap: _openCart,
                        hasCartItems: _cartItems.isNotEmpty,
                      )
                    : _TopBarWithBack(
                        title: _profilePageTitle(),
                        onBack: () => _setProfilePage(
                          _profilePage == _ProfilePage.orderDetails
                              ? _ProfilePage.orders
                              : _ProfilePage.main,
                        ),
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
                              Text(
                                _t('no_login'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _t('continue_auth'),
                                style: const TextStyle(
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
                                  child: Text(
                                    _t('login'),
                                    style: const TextStyle(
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
                                  child: Text(
                                    _t('register'),
                                    style: const TextStyle(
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
                    child: RefreshIndicator(
                      onRefresh: _refreshProfilePageData,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 140),
                        child: _buildAuthorizedProfileContent(),
                      ),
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
        return _t('addresses');
      case _ProfilePage.orders:
        return _t('orders');
      case _ProfilePage.orderDetails:
        return _t('order_details');
      case _ProfilePage.bonuses:
        return _t('bonuses');
      case _ProfilePage.settings:
        return _t('settings');
      case _ProfilePage.main:
        return _t('profile');
    }
  }

  Widget _buildAuthorizedProfileContent() {
    switch (_profilePage) {
      case _ProfilePage.addresses:
        return _buildAddressesPage();
      case _ProfilePage.orders:
        return _buildOrdersPage();
      case _ProfilePage.orderDetails:
        return _buildOrderDetailsPage();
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
                      _userFullName.isEmpty ? _t('user') : _userFullName,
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
        if (_customerId != null) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: OutlinedButton.icon(
              onPressed: _showEditProfileDialog,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(
                _t('edit_profile'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFF7F3F1),
                side: const BorderSide(color: Color(0xFFF7F3F1)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        _ProfileMenuRow(
          icon: Icons.location_on_outlined,
          title: _t('addresses'),
          onTap: () => _setProfilePage(_ProfilePage.addresses),
        ),
        const SizedBox(height: 8),
        _ProfileMenuRow(
          icon: Icons.receipt_long_outlined,
          title: _t('orders'),
          onTap: () => _setProfilePage(_ProfilePage.orders),
        ),
        const SizedBox(height: 8),
        _ProfileMenuRow(
          icon: Icons.stars_outlined,
          title: _t('bonuses'),
          onTap: () => _setProfilePage(_ProfilePage.bonuses),
        ),
        const SizedBox(height: 8),
        _ProfileMenuRow(
          icon: Icons.settings_outlined,
          title: _t('settings'),
          onTap: () => _setProfilePage(_ProfilePage.settings),
        ),
        const SizedBox(height: 8),
        _ProfileMenuRow(
          icon: Icons.lock_outline_rounded,
          title: _t('change_password'),
          onTap: _showChangePasswordDialog,
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton.icon(
            onPressed: _confirmLogout,
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: Text(
              _t('logout'),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
            label: Text(
              _t('delete_account'),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
        if (_userAddresses.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F3F1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _t('no_addresses'),
              style: const TextStyle(
                color: Color(0xFF8C0F16),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        else
          ...List.generate(_userAddresses.length, (index) {
            final address = _userAddresses[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F3F1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFF6FB833).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.location_on_outlined,
                        color: Color(0xFF8C0F16),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _addressTitle(address),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF8C0F16),
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _addressDetails(address),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xB38C0F16),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => _confirmDeleteAddress(index),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: Color(0xFF8C0F16),
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton.icon(
            onPressed: _showAddAddressDialog,
            icon: const Icon(Icons.add_location_alt_outlined, size: 18),
            label: Text(
              _t('add_address'),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
    final allOrders = [..._activeOrders, ..._orderHistory];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (allOrders.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Center(
              child: Text(
                _t('orders_empty'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          )
        else
          ...allOrders.map(
          (order) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _OrderTile(
              number: _safeProfileText(order['number'] ?? ''),
              statusLabel: _localizedOrderStatusDetailed(order['status'] ?? ''),
              statusRaw: order['status'] ?? '',
              date: _safeProfileText(order['date'] ?? ''),
              total: _safeProfileText(order['total'] ?? '', fallback: _formatMoney(0)),
              onTap: () => _openOrderDetails(order),
            ),
          ),
        ),
      ],
    );
  }

  void _openOrderDetails(Map<String, String> order) {
    setState(() {
      _openedOrder = Map<String, String>.from(order);
    });
    _setProfilePage(_ProfilePage.orderDetails);
  }

  String _displayOrderStatus(String raw) {
    final value = raw.trim();
    if (value.isEmpty || RegExp(r'^\?+$').hasMatch(value)) {
      return _t('order_status_in_progress');
    }
    final normalized = value.toLowerCase();
    if (normalized == 'in_progress' ||
        normalized == 'processing' ||
        normalized == 'pending' ||
        normalized == 'paid' ||
        normalized == 'accepted' ||
        normalized == 'in_delivery') {
      return _t('order_status_in_progress');
    }
    if (normalized == 'completed' ||
        normalized == 'done' ||
        normalized == 'finished' ||
        normalized == 'canceled') {
      return _t('order_status_done');
    }
    return value;
  }

  String _localizedOrderStatusDetailed(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (normalized == 'paid' || normalized == 'accepted') {
      return _t('order_status_accepted');
    }
    if (normalized == 'in_delivery' || normalized == 'delivering') {
      return _t('order_status_delivering');
    }
    if (normalized == 'completed' || normalized == 'done' || normalized == 'finished') {
      return _t('order_status_delivered');
    }
    if (normalized == 'canceled' || normalized == 'cancelled') {
      return _t('order_status_canceled');
    }
    return _displayOrderStatus(raw);
  }

  String _safeProfileText(String raw, {String fallback = '-'}) {
    final value = raw.trim();
    if (value.isEmpty || RegExp(r'^\?+$').hasMatch(value)) {
      return fallback;
    }
    return value;
  }

  Widget _buildOrderDetailsPage() {
    final order = _openedOrder;
    if (order == null) {
      return const SizedBox.shrink();
    }
    final status = (order['status'] ?? '').toLowerCase();
    final isActiveForCourier =
        status == 'paid' || status == 'accepted' || status == 'in_delivery';
    final courierName = _safeProfileText(order['courier_name'] ?? '', fallback: '');
    final courierPhone = _safeProfileText(order['courier_phone'] ?? '', fallback: '');
    final courierCar = _safeProfileText(order['courier_car_number'] ?? '', fallback: '');
    final hasCourier =
        courierName.isNotEmpty || courierPhone.isNotEmpty || courierCar.isNotEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F3F1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _OrderDetailsRow(label: _t('order_number'), value: _safeProfileText(order['number'] ?? '')),
          _OrderDetailsRow(label: _t('order_date'), value: _safeProfileText(order['date'] ?? '')),
          _OrderDetailsRow(
            label: _t('order_total'),
            value: _safeProfileText(order['total'] ?? '', fallback: _formatMoney(0)),
          ),
          const SizedBox(height: 8),
          _OrderProgressCard(
            statusRaw: order['status'] ?? '',
            acceptedLabel: _t('order_status_accepted'),
            deliveringLabel: _t('order_status_delivering'),
            deliveredLabel: _t('order_status_delivered'),
            canceledLabel: _t('order_status_canceled'),
          ),
          if (isActiveForCourier && hasCourier) ...[
            const SizedBox(height: 12),
            Text(
              _t('courier_info'),
              style: const TextStyle(
                color: Color(0xFF8C0F16),
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            if (courierName.isNotEmpty)
              _OrderDetailsRow(label: _t('courier_name'), value: courierName),
            if (courierPhone.isNotEmpty)
              _OrderDetailsRow(label: _t('courier_phone'), value: courierPhone),
            if (courierCar.isNotEmpty)
              _OrderDetailsRow(label: _t('courier_car'), value: courierCar),
            if (courierPhone.isNotEmpty) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: () => _callPhone(courierPhone),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6FB833),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.phone_rounded, size: 18),
                  label: Text(
                    _t('call_courier'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ],
          const SizedBox(height: 12),
          Text(
            _t('order_items_title'),
            style: const TextStyle(
              color: Color(0xFF8C0F16),
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          _OrderDetailsRow(
            label: _t('order_items_count'),
            value: _safeProfileText(order['items_count'] ?? '0'),
          ),
        ],
      ),
    );
  }

  Widget _buildBonusesPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _BonusBalanceCard(
          points: '$_bonusPoints',
          label: _tr('Текущие бонусы', 'Joriy bonuslar'),
        ),
        const SizedBox(height: 12),
        _ProfileSectionTitle(title: _t('bonus_history')),
        const SizedBox(height: 8),
        ..._bonusHistory.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _BonusHistoryTile(
              title: _safeProfileText((item['title'] as String?) ?? ''),
              points: _safeProfileText((item['points'] as String?) ?? '0'),
              positive: item['positive'] as bool,
            ),
          ),
        ),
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
          Text(
            _t('language'),
            style: const TextStyle(
              color: Color(0xFF8C0F16),
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          _buildLanguageOption('ru', _tr('Русский', 'Ruscha')),
          const SizedBox(height: 8),
          _buildLanguageOption('uz', "O'zbekcha"),
        ],
      ),
    );
  }

  Widget _buildLanguageOption(String code, String label) {
    final selected = _selectedLanguage == code;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          setState(() => _selectedLanguage = code);
          _persistProfileData();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFF8C0F16).withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? const Color(0xFF8C0F16)
                  : const Color(0xFF8C0F16).withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: const Color(0xFF8C0F16),
                size: 20,
              ),
              const SizedBox(width: 10),
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF8C0F16),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showEditProfileDialog() async {
    if (_customerId == null) return;
    final nameController = TextEditingController(text: _userFullName);
    final phoneController = TextEditingController(
      text: _normalizePhone(_userPhone),
    );
    String? errorText;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: const Color(0xFFF7F3F1),
            title: Text(
              _t('edit_profile'),
              style: const TextStyle(
                color: Color(0xFF8C0F16),
                fontWeight: FontWeight.w700,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(labelText: _t('full_name')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  inputFormatters: const [_uzPhoneFormatter],
                  decoration: const InputDecoration(labelText: 'Phone'),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorText!,
                    style: const TextStyle(
                      color: Color(0xFF8C0F16),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(_t('cancel')),
              ),
              TextButton(
                onPressed: () async {
                  final name = nameController.text.trim();
                  final phone = _normalizePhone(phoneController.text.trim());
                  if (name.isEmpty) {
                    setDialogState(() => errorText = _t('full_name'));
                    return;
                  }
                  if (!_isValidPhone(phone)) {
                    setDialogState(() => errorText = _t('phone_invalid'));
                    return;
                  }
                  final ok = await _updateProfileApi(
                    customerId: _customerId!,
                    name: name,
                    phone: phone,
                  );
                  if (!ok) {
                    setDialogState(() => errorText = _t('profile_save_error'));
                    return;
                  }
                  if (!mounted) return;
                  setState(() {
                    _userFullName = name;
                    _userPhone = phone;
                  });
                  await _persistProfileData();
                  if (!context.mounted) return;
                  Navigator.pop(context);
                },
                child: Text(_t('save')),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showChangePasswordDialog() async {
    if (_customerId == null) return;
    final oldController = TextEditingController();
    final newController = TextEditingController();
    String? errorText;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: const Color(0xFFF7F3F1),
            title: Text(
              _tr('Изменить пароль', 'Parolni o\'zgartirish'),
              style: const TextStyle(
                color: Color(0xFF8C0F16),
                fontWeight: FontWeight.w700,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: oldController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: _tr('Старый пароль', 'Eski parol'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: _tr('Новый пароль', 'Yangi parol'),
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errorText!,
                    style: const TextStyle(
                      color: Color(0xFF8C0F16),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(_tr('Отмена', 'Bekor qilish')),
              ),
              TextButton(
                onPressed: () async {
                  final currentPassword = oldController.text.trim();
                  final newPassword = newController.text.trim();
                  if (currentPassword.isEmpty || newPassword.length < 4) {
                    setDialogState(() {
                      errorText = _tr('Проверьте данные', 'Ma\'lumotlarni tekshiring');
                    });
                    return;
                  }
                  final ok = await _changePasswordApi(
                    customerId: _customerId!,
                    currentPassword: currentPassword,
                    newPassword: newPassword,
                  );
                  if (!ok) {
                    setDialogState(() {
                      errorText = _tr(
                        'Не удалось изменить пароль',
                        'Parolni o\'zgartirib bo\'lmadi',
                      );
                    });
                    return;
                  }
                  if (!context.mounted) return;
                  Navigator.pop(context);
                },
                child: Text(_tr('Сохранить', 'Saqlash')),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showAddAddressDialog() async {
    final titleController = TextEditingController();
    final addressController = TextEditingController();
    final commentController = TextEditingController();
    Point? pickedPoint;
    final newAddress = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        String? errorText;
        return StatefulBuilder(
          builder: (context, setDialogState) => Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: SingleChildScrollView(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F3F1),
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _tr('Новый адрес', 'Yangi manzil'),
                      style: TextStyle(
                        color: Color(0xFF8C0F16),
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 190,
                      width: double.infinity,
                      child: _AddressMapPicker(
                        addressController: addressController,
                        onPointChanged: (point) => pickedPoint = point,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildAddressInputField(
                      controller: titleController,
                      hint: _tr('Название адреса', 'Manzil nomi'),
                    ),
                    const SizedBox(height: 10),
                    _buildAddressInputField(
                      controller: addressController,
                      hint: _tr('Введите адрес', 'Manzilni kiriting'),
                    ),
                    const SizedBox(height: 10),
                    _buildAddressInputField(
                      controller: commentController,
                      hint: _tr('Комментарий (необязательно)', 'Izoh (ixtiyoriy)'),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorText!,
                        style: const TextStyle(
                          color: Color(0xFF8C0F16),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 44,
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6FB833),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          final title = titleController.text.trim();
                          final address = addressController.text.trim();
                          if (title.isEmpty || address.isEmpty) {
                            setDialogState(
                              () => errorText = _tr(
                                'Заполните название и адрес',
                                'Nom va manzilni kiriting',
                              ),
                            );
                            return;
                          }
                          final comment = commentController.text.trim();
                          final result = comment.isEmpty
                              ? '$title: $address'
                              : '$title: $address ($comment)';
                          Navigator.pop(context, result);
                        },
                        child: Text(
                          _tr('Сохранить', 'Saqlash'),
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    if (newAddress == null || newAddress.isEmpty) return;
    final parts = newAddress.split(':');
    final label = parts.isNotEmpty ? parts.first.trim() : '';
    final lineRaw = parts.length > 1 ? parts.sublist(1).join(':').trim() : '';
    final hasComment = lineRaw.endsWith(')') && lineRaw.contains('(');
    final comment = hasComment
        ? lineRaw.substring(lineRaw.lastIndexOf('(') + 1, lineRaw.length - 1)
        : '';
    final addressLine = hasComment
        ? lineRaw.substring(0, lineRaw.lastIndexOf('(')).trim()
        : lineRaw;

    int? createdAddressId;
    if (_customerId != null) {
      createdAddressId = await _createAddressApi(
        customerId: _customerId!,
        label: label,
        addressLine: addressLine,
        comment: comment,
        isDefault: _userAddresses.isEmpty,
        lat: pickedPoint?.latitude,
        lng: pickedPoint?.longitude,
      );
    }

    if (createdAddressId != null && _customerId != null) {
      await _loadAddressesFromApi(_customerId!);
      if (!_userAddresses.contains(newAddress)) {
        setState(() {
          _userAddresses.add(newAddress);
          _addressIdByValue[newAddress] = createdAddressId!;
        });
      }
    } else {
      setState(() {
        _userAddresses.add(newAddress);
        if (createdAddressId != null) {
          _addressIdByValue[newAddress] = createdAddressId;
        }
      });
    }
    _persistProfileData();
  }

  Widget _buildAddressInputField({
    required TextEditingController controller,
    required String hint,
  }) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF8C0F16), width: 1.4),
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: controller,
        style: const TextStyle(
          color: Color(0xFF8C0F16),
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          hintText: hint,
          hintStyle: const TextStyle(
            color: Color(0xFF8C0F16),
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAddress(int index) async {
    if (index < 0 || index >= _userAddresses.length) return;
    final raw = _userAddresses[index];
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('Удалить адрес?', 'Manzilni o\'chirishmi?')),
        content: Text(
          _tr(
            'Адрес будет удален из сохраненных.',
            'Manzil saqlangan ro\'yxatdan o\'chiriladi.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_tr('Отмена', 'Bekor qilish')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_tr('Удалить', 'O\'chirish')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    var addressId = _addressIdByValue[raw];
    if (_customerId != null && addressId == null) {
      await _loadAddressesFromApi(_customerId!);
      addressId = _addressIdByValue[raw];
    }
    if (_customerId != null && addressId != null) {
      final deleted = await _deleteAddressApi(
        customerId: _customerId!,
        addressId: addressId,
      );
      if (deleted) {
        await _loadAddressesFromApi(_customerId!);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _tr(
                  'Не удалось удалить адрес на сервере',
                  'Serverda manzilni o\'chirib bo\'lmadi',
                ),
              ),
            ),
          );
        }
        return;
      }
    } else if (_customerId == null) {
      setState(() {
        _userAddresses.removeAt(index);
        _addressIdByValue.remove(raw);
      });
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _tr(
                'Адрес не синхронизирован с сервером',
                'Manzil server bilan sinxronlanmagan',
              ),
            ),
          ),
        );
      }
      return;
    }
    _persistProfileData();
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('Выйти из аккаунта?', 'Akkauntdan chiqilsinmi?')),
        content: Text(_tr('Подтвердите действие.', 'Amalni tasdiqlang.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_tr('Отмена', 'Bekor qilish')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_tr('Выйти', 'Chiqish')),
          ),
        ],
      ),
    );
    if (ok == true) _logoutAccount();
  }

  Future<void> _confirmDeleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('Удалить аккаунт?', 'Akkauntni o\'chirishmi?')),
        content: Text(
          _tr(
            'Это действие нельзя отменить.',
            'Bu amalni bekor qilib bo\'lmaydi.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_tr('Отмена', 'Bekor qilish')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_tr('Удалить', 'O\'chirish')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (_customerId != null) {
      final deleted = await _deleteAccountApi(_customerId!);
      if (!deleted) return;
    }
    _deleteAccount();
  }

  Future<void> _showAboutCompanyDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF7F3F1),
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A000000),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 112,
                  height: 112,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8C0F16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Image.asset(
                    'assets/icons/logo_v3.png',
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _tr('О компании', 'Kompaniya haqida'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF8C0F16),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _companyDescription.isEmpty
                      ? 'Tomir'
                      : _companyDescription,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xCC8C0F16),
                  ),
                ),
                const SizedBox(height: 10),
                _AboutCompanyLine(
                  label: _tr('Название:', 'Nomi:'),
                  value: _companyName.isEmpty ? '-' : _companyName,
                ),
                _AboutCompanyLine(
                  label: _tr('Адрес:', 'Manzil:'),
                  value: _companyAddress.isEmpty ? '-' : _companyAddress,
                ),
                _AboutCompanyLine(
                  label: _tr('Телефон:', 'Telefon:'),
                  value: _companyPhone.isEmpty ? '-' : _companyPhone,
                ),
                _AboutCompanyLine(
                  label: _tr('Время работы:', 'Ish vaqti:'),
                  value: _companyWorkTime.isEmpty ? '-' : _companyWorkTime,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: ElevatedButton.icon(
                          onPressed: () => _openExternalLink(
                            'https://instagram.com/tomir.uz',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFE1306C),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.camera_alt_outlined, size: 18),
                          label: const Text(
                            'Instagram',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: ElevatedButton.icon(
                          onPressed: () => _openExternalLink(
                            'https://t.me/tomir_uz',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF27A7E7),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.send_rounded, size: 18),
                          label: const Text(
                            'Telegram',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openExternalLink(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _callPhone(String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.isEmpty) return;
    final uri = Uri.parse('tel:$digits');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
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
            if (_bannerImages.isEmpty)
              Center(
                child: Image.asset(
                  'assets/icons/logo_v2.png',
                  fit: BoxFit.contain,
                ),
              )
            else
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
              child: Text(
                _t('all'),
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

class _AddressMapPicker extends StatefulWidget {
  const _AddressMapPicker({
    required this.addressController,
    this.onPointChanged,
  });

  final TextEditingController addressController;
  final ValueChanged<Point>? onPointChanged;

  @override
  State<_AddressMapPicker> createState() => _AddressMapPickerState();
}

class _AddressMapPickerState extends State<_AddressMapPicker> {
  static const Point _initialPoint = Point(
    latitude: 41.311081,
    longitude: 69.240562,
  );
  static const String _yandexGeocoderApiKey = String.fromEnvironment(
    'YANDEX_GEOCODER_API_KEY',
    defaultValue: '4d187c1b-bdd7-41f4-8674-5baa6ccdd901',
  );

  YandexMapController? _controller;
  Timer? _debounce;
  bool _userLayerEnabled = false;
  int _reverseGeocodeRequestId = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0x338C0F16)),
        ),
        alignment: Alignment.center,
        child: const Icon(
          Icons.map_outlined,
          color: Color(0x66000000),
          size: 34,
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        children: [
          YandexMap(
            onMapCreated: (controller) async {
              _controller = controller;
              await _controller!.moveCamera(
                CameraUpdate.newCameraPosition(
                  const CameraPosition(target: _initialPoint, zoom: 15),
                ),
              );
              await _enableUserLayer();
              _updateAddressFromPoint(_initialPoint);
            },
            onCameraPositionChanged: (cameraPosition, _, isFinished) {
              if (!isFinished) return;
              _updateAddressFromPoint(cameraPosition.target);
            },
            mapObjects: const [],
          ),
          Positioned(
            right: 10,
            bottom: 10,
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 2,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _centerOnUser,
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(
                    Icons.my_location,
                    size: 20,
                    color: Color(0xFF8C0F16),
                  ),
                ),
              ),
            ),
          ),
          const IgnorePointer(
            child: Center(
              child: Icon(
                Icons.place,
                size: 36,
                color: Color(0xFF8C0F16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _updateAddressFromPoint(Point point) {
    widget.onPointChanged?.call(point);
    _debounce?.cancel();
    final requestId = ++_reverseGeocodeRequestId;
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      final resolvedAddress = await _reverseGeocode(point);
      if (!mounted || requestId != _reverseGeocodeRequestId) return;

      final text = (resolvedAddress ?? '').trim().isNotEmpty
          ? resolvedAddress!.trim()
          : _coordsText(point);
      widget.addressController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
  }

  String _coordsText(Point point) {
    final lat = point.latitude.toStringAsFixed(6);
    final lon = point.longitude.toStringAsFixed(6);
    return '$lat, $lon';
  }

  Future<String?> _reverseGeocode(Point point) async {
    final yandexHttpAddress = await _reverseGeocodeViaYandexHttp(point);
    if ((yandexHttpAddress ?? '').trim().isNotEmpty) {
      return yandexHttpAddress;
    }

    SearchSession? session;
    try {
      final (searchSession, resultFuture) = await YandexSearch.searchByPoint(
        point: point,
        zoom: 18,
        searchOptions: const SearchOptions(
          searchType: SearchType.geo,
          resultPageSize: 10,
        ),
      );
      session = searchSession;
      final result = await resultFuture;
      final best = _pickBestSearchItem(result.items ?? const []);
      if (best == null) return null;

      final compact = _compactAddressFromSearchItem(best);
      if (compact != null) return compact;

      final toponym = best.toponymMetadata?.address.formattedAddress;
      if ((toponym ?? '').trim().isNotEmpty) return toponym;

      final business = best.businessMetadata?.address.formattedAddress;
      if ((business ?? '').trim().isNotEmpty) return business;

      if (best.name.trim().isNotEmpty) return best.name;
    } catch (_) {
      // Fall through to HTTP fallback.
    } finally {
      if (session != null) {
        try {
          await session.close();
        } catch (_) {}
      }
    }

    try {
      final lat = point.latitude.toStringAsFixed(6);
      final lon = point.longitude.toStringAsFixed(6);
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=$lat&lon=$lon&zoom=18&addressdetails=1&accept-language=ru',
      );
      final response = await http.get(
        uri,
        headers: const {
          'User-Agent': 'TomirMobile/1.0',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 8));
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final compact = _compactAddressFromNominatim(body);
      if (compact != null) return compact;
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _reverseGeocodeViaYandexHttp(Point point) async {
    if (_yandexGeocoderApiKey.trim().isEmpty) return null;
    try {
      final uri = Uri.https('geocode-maps.yandex.ru', '/1.x', {
        'apikey': _yandexGeocoderApiKey.trim(),
        'geocode': '${point.longitude},${point.latitude}',
        'format': 'json',
        'lang': 'ru_RU',
        'results': '5',
        'kind': 'house',
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final responseNode = body['response'];
      if (responseNode is! Map<String, dynamic>) return null;
      final collection = responseNode['GeoObjectCollection'];
      if (collection is! Map<String, dynamic>) return null;
      final members = collection['featureMember'];
      if (members is! List || members.isEmpty) return null;

      String? best;
      var bestScore = -1;
      for (final raw in members.whereType<Map>()) {
        final geoObject = raw['GeoObject'];
        if (geoObject is! Map<String, dynamic>) continue;
        final meta = geoObject['metaDataProperty'];
        if (meta is! Map<String, dynamic>) continue;
        final geocoderMeta = meta['GeocoderMetaData'];
        if (geocoderMeta is! Map<String, dynamic>) continue;
        final address = geocoderMeta['Address'];
        if (address is! Map<String, dynamic>) continue;
        final components = address['Components'];
        if (components is! List) continue;

        String pick(String kind) {
          for (final c in components.whereType<Map>()) {
            final k = (c['kind'] ?? '').toString();
            final name = (c['name'] ?? '').toString().trim();
            if (k == kind && name.isNotEmpty) return name;
          }
          return '';
        }

        final locality = pick('locality');
        final district = pick('district');
        final area = pick('area');
        final province = pick('province');
        final street = pick('street');
        final house = pick('house');
        final streetLine = [street, house].where((e) => e.isNotEmpty).join(' ');
        if (streetLine.isEmpty) continue;
        final line2 = [locality, district, area, province]
            .where((e) => e.isNotEmpty)
            .toSet()
            .join(', ');
        final value = [streetLine, line2].where((e) => e.isNotEmpty).join(', ');
        var score = 0;
        if (street.isNotEmpty) score += 4;
        if (house.isNotEmpty) score += 8;
        if (locality.toLowerCase().contains('ташкент')) score += 2;
        if (score > bestScore) {
          bestScore = score;
          best = value;
        }
      }
      return best;
    } catch (_) {
      return null;
    }
  }

  SearchItem? _pickBestSearchItem(List<SearchItem> items) {
    if (items.isEmpty) return null;
    int scoreOf(SearchItem item) {
      final components = item.toponymMetadata?.address.addressComponents;
      if (components == null) return 0;
      final hasHouse = (components[SearchComponentKind.house] ?? '').trim().isNotEmpty;
      final hasStreet =
          (components[SearchComponentKind.street] ?? '').trim().isNotEmpty;
      final hasLocality =
          (components[SearchComponentKind.locality] ?? '').trim().isNotEmpty;
      var score = 0;
      if (hasStreet) score += 4;
      if (hasHouse) score += 6;
      if (hasLocality) score += 1;
      return score;
    }

    SearchItem best = items.first;
    var bestScore = scoreOf(best);
    for (final item in items.skip(1)) {
      final score = scoreOf(item);
      if (score > bestScore) {
        best = item;
        bestScore = score;
      }
    }
    return best;
  }

  String? _compactAddressFromSearchItem(SearchItem item) {
    final components = item.toponymMetadata?.address.addressComponents;
    if (components == null || components.isEmpty) return null;
    final street = (components[SearchComponentKind.street] ?? '').trim();
    final house = (components[SearchComponentKind.house] ?? '').trim();
    final locality = (components[SearchComponentKind.locality] ?? '').trim();
    final district = (components[SearchComponentKind.district] ?? '').trim();
    final area = (components[SearchComponentKind.area] ?? '').trim();
    final province = (components[SearchComponentKind.province] ?? '').trim();
    final region = (components[SearchComponentKind.region] ?? '').trim();

    final line1 = [street, house].where((e) => e.isNotEmpty).join(' ');
    final line2 = [
      locality,
      district,
      area,
      province,
      region,
    ].where((e) => e.isNotEmpty).toSet().join(', ');
    if (line1.isEmpty) return null;
    final compact = [line1, line2].where((e) => e.isNotEmpty).join(', ');
    return compact.isEmpty ? null : compact;
  }

  String? _compactAddressFromNominatim(Map<String, dynamic> body) {
    final addrRaw = body['address'];
    if (addrRaw is! Map) return null;
    final address = Map<String, dynamic>.from(addrRaw);
    String pick(List<String> keys) {
      for (final key in keys) {
        final value = (address[key] ?? '').toString().trim();
        if (value.isNotEmpty) return value;
      }
      return '';
    }

    final street = pick(['road', 'pedestrian', 'residential']);
    final house = pick(['house_number']);
    final locality = pick(['city', 'town', 'village', 'hamlet', 'suburb']);
    final district = pick(['city_district', 'state_district', 'county']);
    final area = pick(['district']);
    final region = pick(['state', 'region']);

    final line1 = [street, house].where((e) => e.isNotEmpty).join(' ');
    final line2 = [locality, district, area, region]
        .where((e) => e.isNotEmpty)
        .toSet()
        .join(', ');
    if (line1.isEmpty) return null;
    final compact = [line1, line2].where((e) => e.isNotEmpty).join(', ');
    return compact.isEmpty ? null : compact;
  }

  Future<void> _enableUserLayer() async {
    if (_controller == null || _userLayerEnabled) return;
    final allowed = await _ensureLocationPermission();
    if (!allowed) return;
    _userLayerEnabled = true;
    try {
      await _controller!.toggleUserLayer(
        visible: true,
        headingEnabled: true,
        autoZoomEnabled: false,
      );
    } catch (_) {}
  }

  Future<void> _centerOnUser() async {
    if (_controller == null) return;
    await _enableUserLayer();
    try {
      final position = await _controller!.getUserCameraPosition();
      if (position == null) return;
      await _controller!.moveCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: position.target, zoom: 16),
        ),
      );
    } catch (_) {}
  }

  Future<bool> _ensureLocationPermission() async {
    if (kIsWeb) return false;
    final status = await Permission.locationWhenInUse.status;
    if (status.isGranted) return true;
    final result = await Permission.locationWhenInUse.request();
    return result.isGranted;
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

class _AboutCompanyLine extends StatelessWidget {
  const _AboutCompanyLine({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF8C0F16),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xCC8C0F16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SimplePickerSheet extends StatelessWidget {
  const _SimplePickerSheet({
    required this.title,
    required this.options,
    this.emptyLabel,
    this.addLabel,
    this.onAddTap,
  });

  final String title;
  final List<String> options;
  final String? emptyLabel;
  final String? addLabel;
  final VoidCallback? onAddTap;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF7F3F1),
            borderRadius: BorderRadius.circular(18),
          ),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0x338C0F16),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF8C0F16),
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              if (options.isEmpty)
                Text(
                  emptyLabel ?? 'Пусто',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0x998C0F16),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                )
              else
                ...options.map(
                  (o) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SizedBox(
                      height: 42,
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => Navigator.of(context).pop(o),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                o,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF8C0F16),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (addLabel != null && onAddTap != null)
                SizedBox(
                  height: 42,
                  child: Material(
                    color: const Color(0xFF6FB833),
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: onAddTap,
                      child: Center(
                        child: Text(
                          addLabel!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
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

class _OrderTile extends StatelessWidget {
  const _OrderTile({
    required this.number,
    required this.statusLabel,
    required this.statusRaw,
    required this.date,
    required this.total,
    this.onTap,
  });

  final String number;
  final String statusLabel;
  final String statusRaw;
  final String date;
  final String total;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF7F3F1),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      number,
                      style: const TextStyle(
                        color: Color(0xFF8C0F16),
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  _OrderStatusChip(statusRaw: statusRaw, label: statusLabel),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                date,
                style: const TextStyle(
                  color: Color(0xB38C0F16),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      total,
                      style: const TextStyle(
                        color: Color(0xFF8C0F16),
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  if (onTap != null)
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFF8C0F16),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderStatusChip extends StatelessWidget {
  const _OrderStatusChip({
    required this.statusRaw,
    required this.label,
  });

  final String statusRaw;
  final String label;

  @override
  Widget build(BuildContext context) {
    final normalized = statusRaw.toLowerCase();
    final isCanceled = normalized == 'canceled' || normalized == 'cancelled';
    final bg = isCanceled ? const Color(0xFFD84343) : const Color(0xFF6FB833);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _OrderProgressCard extends StatelessWidget {
  const _OrderProgressCard({
    required this.statusRaw,
    required this.acceptedLabel,
    required this.deliveringLabel,
    required this.deliveredLabel,
    required this.canceledLabel,
  });

  final String statusRaw;
  final String acceptedLabel;
  final String deliveringLabel;
  final String deliveredLabel;
  final String canceledLabel;

  @override
  Widget build(BuildContext context) {
    final status = statusRaw.toLowerCase();
    final canceled = status == 'canceled' || status == 'cancelled';
    final accepted =
        status == 'paid' ||
        status == 'accepted' ||
        status == 'in_delivery' ||
        status == 'completed';
    final delivering = status == 'in_delivery' || status == 'completed';
    final delivered = status == 'completed';

    if (canceled) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(Icons.cancel_outlined, color: Color(0xFFD84343)),
            const SizedBox(width: 8),
            Text(
              canceledLabel,
              style: const TextStyle(
                color: Color(0xFFD84343),
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          _OrderProcessRow(label: acceptedLabel, active: accepted),
          _OrderProcessRow(label: deliveringLabel, active: delivering),
          _OrderProcessRow(label: deliveredLabel, active: delivered, isLast: true),
        ],
      ),
    );
  }
}

class _OrderProcessRow extends StatelessWidget {
  const _OrderProcessRow({
    required this.label,
    required this.active,
    this.isLast = false,
  });

  final String label;
  final bool active;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? const Color(0xFF6FB833) : const Color(0x338C0F16),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: const Color(0xFF8C0F16),
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderDetailsRow extends StatelessWidget {
  const _OrderDetailsRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              '$label:',
              style: const TextStyle(
                color: Color(0xAA8C0F16),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Color(0xFF8C0F16),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BonusBalanceCard extends StatelessWidget {
  const _BonusBalanceCard({
    required this.points,
    required this.label,
  });

  final String points;
  final String label;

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
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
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
    this.oldPrice = '',
    this.discountLabel = 'Скидка',
    this.addLabel = 'Добавить',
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
  final String oldPrice;
  final String discountLabel;
  final String addLabel;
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
    final subtitleText = subtitle.trim();
    final oldPriceText = oldPrice.trim();
    final secondaryLine = oldPriceText.isNotEmpty ? oldPriceText : subtitleText;
    final hasSecondaryLine = secondaryLine.isNotEmpty;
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
                SizedBox(height: hasSecondaryLine ? (2.8 * scale) : (1.4 * scale)),
                if (hasSecondaryLine) ...[
                  if (oldPriceText.isNotEmpty)
                    Row(
                      children: [
                        Text(
                          discountLabel,
                          style: TextStyle(
                            color: const Color(0xFFFF2D2D),
                            fontSize: subtitleSize,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(width: 3 * scale),
                        Expanded(
                          child: Text(
                            secondaryLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: subtitleSize,
                              decoration: TextDecoration.lineThrough,
                              decorationColor: const Color(0xFFFF2D2D),
                              decorationThickness: 2,
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      secondaryLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: subtitleSize,
                      ),
                    ),
                  SizedBox(height: 2.8 * scale),
                ],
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
                          child: Text(addLabel),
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
    required this.homeLabel,
    required this.categoriesLabel,
    required this.profileLabel,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final String homeLabel;
  final String categoriesLabel;
  final String profileLabel;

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
                            label: homeLabel,
                            isSelected: selectedIndex == 0,
                            onTap: () => onSelect(0),
                          ),
                          _NavItem(
                            width: itemWidth,
                            scale: scale,
                            assetPath: 'assets/icons/categories.svg',
                            label: categoriesLabel,
                            isSelected: selectedIndex == 1,
                            onTap: () => onSelect(1),
                          ),
                          _NavItem(
                            width: itemWidth,
                            scale: scale,
                            assetPath: 'assets/icons/profile.svg',
                            label: profileLabel,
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
    required this.onLogoTap,
    required this.onCartTap,
    required this.hasCartItems,
  });

  final VoidCallback onLogoTap;
  final VoidCallback onCartTap;
  final bool hasCartItems;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 46,
          height: 46,
          child: InkWell(
            onTap: onLogoTap,
            borderRadius: BorderRadius.circular(23),
            child: Center(
              child: Image.asset(
                'assets/icons/logo_v2.png',
                width: 28,
                height: 28,
                fit: BoxFit.contain,
              ),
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
    required this.onLogoTap,
    required this.onCartTap,
    required this.hasCartItems,
  });

  final String title;
  final VoidCallback onLogoTap;
  final VoidCallback onCartTap;
  final bool hasCartItems;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 46,
          height: 46,
          child: InkWell(
            onTap: onLogoTap,
            borderRadius: BorderRadius.circular(23),
            child: Center(
              child: Image.asset(
                'assets/icons/logo_v2.png',
                width: 28,
                height: 28,
                fit: BoxFit.contain,
              ),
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
  const _SearchField({
    required this.hint,
    this.controller,
    this.onChanged,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;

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
        children: [
          const Icon(Icons.search, color: Colors.black87, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: hint,
                hintStyle: const TextStyle(
                  color: Colors.black54,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
