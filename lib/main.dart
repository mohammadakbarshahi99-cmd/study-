import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

const _secureStorage = FlutterSecureStorage();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final settings = AppSettings();
  await settings.load();

  final prefs = await SharedPreferences.getInstance();
  final loggedIn = prefs.getBool('logged_in') ?? false;

  runApp(
    StudyPlannerApp(
      settings: settings,
      initiallyLoggedIn: loggedIn,
    ),
  );
}

// =====================================================
// تنظیمات برنامه
// =====================================================

class AppSettings extends ChangeNotifier {
  bool isDarkMode = false;
  double fontSize = 16;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    isDarkMode = prefs.getBool('dark_mode') ?? false;
    fontSize = (prefs.getDouble('font_size') ?? 16).clamp(12, 24).toDouble();
  }

  Future<void> setDarkMode(bool value) async {
    isDarkMode = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_mode', value);
  }

  Future<void> setFontSize(double value) async {
    fontSize = value.clamp(12, 24).toDouble();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('font_size', fontSize);
  }
}

// =====================================================
// قالب ظاهری
// =====================================================

class AppTheme {
  static const primary = Color(0xFF2563EB);

  static ThemeData light(double fontSize) => _build(Brightness.light, fontSize);
  static ThemeData dark(double fontSize) => _build(Brightness.dark, fontSize);

  static ThemeData _build(Brightness brightness, double fontSize) {
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: brightness == Brightness.light
          ? Colors.white
          : const Color(0xFF101827),
      appBarTheme: AppBarTheme(
        backgroundColor: brightness == Brightness.light
            ? Colors.white
            : const Color(0xFF101827),
        foregroundColor: scheme.primary,
        elevation: 0,
        centerTitle: true,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brightness == Brightness.light
            ? const Color(0xFFEFF6FF)
            : const Color(0xFF1E293B),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textTheme: ThemeData(brightness: brightness)
          .textTheme
          .apply(fontSizeFactor: fontSize / 16),
    );
  }
}

// =====================================================
// تبدیل تاریخ شمسی <-> میلادی (الگوریتم جلالی)
// =====================================================

class JalaliDate {
  final int year;
  final int month;
  final int day;

  const JalaliDate(this.year, this.month, this.day);

  static bool isLeap(int year) {
    // الگوریتم استاندارد جلالی
    return ((year - 979) % 33) % 4 == 1;
  }

  static int monthLength(int year, int month) {
    if (month <= 6) return 31;
    if (month <= 11) return 30;
    return isLeap(year) ? 30 : 29;
  }

  static List<int> _g2j(int gy, int gm, int gd) {
    final gDays = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
    final gy2 = (gm > 2) ? gy + 1 : gy;
    var days = 355666 + (365 * gy) + ((gy2 + 3) ~/ 4) -
        ((gy2 + 99) ~/ 100) + ((gy2 + 399) ~/ 400) +
        gd + gDays[gm - 1];
    var jy = -1595 + (33 * (days ~/ 12053));
    days %= 12053;
    jy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      jy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    int jm, jd;
    if (days < 186) {
      jm = 1 + (days ~/ 31);
      jd = 1 + (days % 31);
    } else {
      jm = 7 + ((days - 186) ~/ 30);
      jd = 1 + ((days - 186) % 30);
    }
    return [jy, jm, jd];
  }

  static List<int> _j2g(int jy, int jm, int jd) {
    var jy2 = jy + 1595;
    var days = -355668 + (365 * jy2) + ((jy2 ~/ 33) * 8) +
        (((jy2 % 33) + 3) ~/ 4) + jd +
        ((jm < 7) ? (jm - 1) * 31 : ((jm - 7) * 30) + 186);
    var gy = 400 * (days ~/ 146097);
    days %= 146097;
    if (days > 36524) {
      gy += 100 * (--days ~/ 36524);
      days %= 36524;
      if (days >= 365) days++;
    }
    gy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      gy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    var gd = days + 1;
    final gMonths = [0, 31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    final isLeap = (gy % 4 == 0 && gy % 100 != 0) || (gy % 400 == 0);
    gMonths[2] = isLeap ? 29 : 28;
    int gm;
    for (gm = 1; gm <= 12; gm++) {
      if (gd <= gMonths[gm]) break;
      gd -= gMonths[gm];
    }
    return [gy, gm, gd];
  }

  /// میلادی -> شمسی
  factory JalaliDate.fromGregorian(DateTime dt) {
    final parts = _g2j(dt.year, dt.month, dt.day);
    return JalaliDate(parts[0], parts[1], parts[2]);
  }

  /// شمسی -> میلادی (DateTime)
  DateTime toGregorian() {
    final p = _j2g(year, month, day);
    return DateTime(p[0], p[1], p[2]);
  }

  /// پارس رشته YYYY/MM/DD یا YYYY-MM-DD
  static JalaliDate? tryParse(String input) {
    final m = RegExp(r'^(\d{4})[\/\-](\d{1,2})[\/\-](\d{1,2})$')
        .firstMatch(input.trim());
    if (m == null) return null;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    if (mo < 1 || mo > 12) return null;
    if (d < 1 || d > monthLength(y, mo)) return null;
    return JalaliDate(y, mo, d);
  }

  String format() => '$year/${month.toString().padLeft(2, '0')}/${day.toString().padLeft(2, '0')}';

  @override
  String toString() => format();
}

// =====================================================
// مدل‌ها
// =====================================================

class ClassSlot {
  final String day;
  final String subject;
  final String start;
  final String end;

  const ClassSlot({
    required this.day,
    required this.subject,
    required this.start,
    required this.end,
  });

  Map<String, dynamic> toJson() => {
    'day': day, 'subject': subject, 'start': start, 'end': end,
  };

  factory ClassSlot.fromJson(Map<String, dynamic> j) => ClassSlot(
    day: (j['day'] ?? '').toString(),
    subject: (j['subject'] ?? '').toString(),
    start: (j['start'] ?? '').toString(),
    end: (j['end'] ?? '').toString(),
  );
}

class ExamEntry {
  final String subject;
  final String date; // شمسی YYYY/MM/DD
  final String topics;

  const ExamEntry({required this.subject, required this.date, required this.topics});

  Map<String, dynamic> toJson() => {'subject': subject, 'date': date, 'topics': topics};

  factory ExamEntry.fromJson(Map<String, dynamic> j) => ExamEntry(
    subject: (j['subject'] ?? '').toString(),
    date: (j['date'] ?? '').toString(),
    topics: (j['topics'] ?? '').toString(),
  );
}

class QuizQuestion {
  final String question;
  final List<String> options;
  final int correctIndex;

  const QuizQuestion({
    required this.question,
    required this.options,
    required this.correctIndex,
  });

  Map<String, dynamic> toJson() => {
    'question': question,
    'options': options,
    'correctIndex': correctIndex,
  };

  factory QuizQuestion.fromJson(Map<String, dynamic> j) => QuizQuestion(
    question: (j['question'] ?? '').toString(),
    options: List<String>.from(j['options'] ?? const []),
    correctIndex: (j['correctIndex'] ?? 0) as int,
  );
}

// =====================================================
// اعتبارسنجی
// =====================================================

int? timeToMinutes(String v) {
  final m = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(v.trim());
  if (m == null) return null;
  return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
}

String? validatePassword(String? value) {
  final p = value ?? '';
  if (p.runes.length < 8) return 'رمز باید حداقل ۸ کاراکتر باشد';
  if (!RegExp(r'[A-Za-z\u0600-\u06FF]').hasMatch(p)) return 'حداقل یک حرف لازم است';
  if (!RegExp(r'[0-9]').hasMatch(p)) return 'حداقل یک عدد لازم است';
  if (!RegExp(r'[^A-Za-z0-9\u0600-\u06FF]').hasMatch(p)) return 'حداقل یک کاراکتر ویژه لازم است';
  return null;
}

// =====================================================
// ذخیره/بازیابی رمز
// =====================================================

Future<void> savePasswordHash(String password) async {
  final random = Random.secure();
  final saltBytes = List<int>.generate(16, (_) => random.nextInt(256));
  final salt = base64UrlEncode(saltBytes);
  final hash = sha256.convert(utf8.encode('$salt:$password')).toString();
  await _secureStorage.write(key: 'password_salt', value: salt);
  await _secureStorage.write(key: 'password_hash', value: hash);
}

Future<bool> verifyPassword(String password) async {
  final salt = await _secureStorage.read(key: 'password_salt');
  final hash = await _secureStorage.read(key: 'password_hash');
  if (salt == null || hash == null) return false;
  final computed = sha256.convert(utf8.encode('$salt:$password')).toString();
  return computed == hash;
}

// =====================================================
// خواندن/نوشتن JSON
// =====================================================

Future<List<T>> readJsonList<T>(
  String key,
  T Function(Map<String, dynamic>) fromJson,
) async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(key);
  if (raw == null || raw.trim().isEmpty) return <T>[];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return <T>[];
    return decoded
        .where((e) => e is Map)
        .map((e) => fromJson(Map<String, dynamic>.from(e)))
        .toList();
  } catch (_) {
    return <T>[];
  }
}

Future<void> writeJsonList<T>(
  String key,
  List<T> values,
  Map<String, dynamic> Function(T) toJson,
) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(key, jsonEncode(values.map(toJson).toList()));
}

// =====================================================
// برنامه اصلی
// =====================================================

class StudyPlannerApp extends StatelessWidget {
  final AppSettings settings;
  final bool initiallyLoggedIn;

  const StudyPlannerApp({
    super.key,
    required this.settings,
    required this.initiallyLoggedIn,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        return MaterialApp(
          title: 'برنامه‌ریز مطالعه',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(settings.fontSize),
          darkTheme: AppTheme.dark(settings.fontSize),
          themeMode: settings.isDarkMode ? ThemeMode.dark : ThemeMode.light,
          locale: const Locale('fa'),
          supportedLocales: const [Locale('fa'), Locale('en')],
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: initiallyLoggedIn
                ? LoginScreen(settings: settings)
                : RegisterScreen(settings: settings),
          ),
        );
      },
    );
  }
}

// =====================================================
// صفحه ثبت‌نام
// =====================================================

class RegisterScreen extends StatefulWidget {
  final AppSettings settings;
  const RegisterScreen({super.key, required this.settings});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _nationalId = TextEditingController();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _password = TextEditingController();

  bool _obscure = true;
  bool _saving = false;

  @override
  void dispose() {
    _phone.dispose(); _nationalId.dispose();
    _firstName.dispose(); _lastName.dispose(); _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('phone', _phone.text.trim());
      await prefs.setString('nationalId', _nationalId.text.trim());
      await prefs.setString('firstName', _firstName.text.trim());
      await prefs.setString('lastName', _lastName.text.trim());
      await savePasswordHash(_password.text);
      await prefs.setBool('logged_in', true);

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => HomeShell(settings: widget.settings)),
        (_) => false,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ذخیره اطلاعات انجام نشد؛ دوباره تلاش کنید.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    TextInputType keyboard = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: c,
      keyboardType: keyboard,
      textDirection: TextDirection.rtl,
      decoration: InputDecoration(labelText: label),
      validator: validator,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 20),
                    Text(
                      'ثبت‌نام',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text('برای شروع اطلاعات خود را وارد کنید'),
                    const SizedBox(height: 28),
                    _field(_firstName, 'نام', validator: (v) =>
                        v == null || v.trim().isEmpty ? 'نام را وارد کنید' : null),
                    const SizedBox(height: 14),
                    _field(_lastName, 'نام خانوادگی', validator: (v) =>
                        v == null || v.trim().isEmpty ? 'نام خانوادگی را وارد کنید' : null),
                    const SizedBox(height: 14),
                    _field(_phone, 'شماره تلفن', keyboard: TextInputType.phone,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'شماره تلفن را وارد کنید';
                        if (!RegExp(r'^09\d{9}$').hasMatch(v.trim())) return 'شماره باید مانند 09123456789 باشد';
                        return null;
                      }),
                    const SizedBox(height: 14),
                    _field(_nationalId, 'کد ملی', keyboard: TextInputType.number,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'کد ملی را وارد کنید';
                        if (!RegExp(r'^\d{10}$').hasMatch(v.trim())) return 'کد ملی باید ۱۰ رقم باشد';
                        return null;
                      }),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: 'رمز عبور',
                        helperText: 'حداقل ۸ کاراکتر: حرف + عدد + کاراکتر ویژه',
                        suffixIcon: IconButton(
                          tooltip: _obscure ? 'نمایش رمز' : 'مخفی کردن رمز',
                          icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      validator: validatePassword,
                    ),
                    const SizedBox(height: 26),
                    ElevatedButton(
                      onPressed: _saving ? null : _submit,
                      child: _saving
                          ? const SizedBox(width: 22, height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('ثبت‌نام و ورود'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================
// صفحه ورود مجدد
// =====================================================

class LoginScreen extends StatefulWidget {
  final AppSettings settings;
  const LoginScreen({super.key, required this.settings});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; });
    try {
      final ok = await verifyPassword(_password.text);
      if (!ok) {
        setState(() { _error = 'رمز عبور نادرست است.'; _busy = false; });
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('logged_in', true);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => HomeShell(settings: widget.settings)),
        (_) => false,
      );
    } catch (_) {
      setState(() { _error = 'خطا در بررسی رمز.'; _busy = false; });
    }
  }

  Future<void> _resetAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('حذف حساب؟'),
          content: const Text('با این کار اطلاعات حساب و رمز پاک می‌شود و باید دوباره ثبت‌نام کنید.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await _secureStorage.deleteAll();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => RegisterScreen(settings: widget.settings)),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 20),
                    Text(
                      'ورود',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text('برای ادامه، رمز عبور خود را وارد کنید'),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: 'رمز عبور',
                        errorText: _error,
                        suffixIcon: IconButton(
                          tooltip: _obscure ? 'نمایش رمز' : 'مخفی کردن رمز',
                          icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      validator: (v) => (v == null || v.isEmpty) ? 'رمز را وارد کنید' : null,
                    ),
                    const SizedBox(height: 26),
                    ElevatedButton(
                      onPressed: _busy ? null : _login,
                      child: _busy
                          ? const SizedBox(width: 22, height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('ورود'),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _resetAccount,
                      child: const Text('فراموشی رمز / حذف حساب'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================
// پوسته اصلی
// =====================================================

class HomeShell extends StatefulWidget {
  final AppSettings settings;
  const HomeShell({super.key, required this.settings});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 1;

  @override
  Widget build(BuildContext context) {
    final pages = [
      SettingsTab(settings: widget.settings),
      const HomeTab(),
      const ExamPlanTab(),
      const QuizTab(),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: IndexedStack(index: _index, children: pages),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _index,
          onTap: (v) => setState(() => _index = v),
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.settings_outlined),
              activeIcon: Icon(Icons.settings),
              label: 'تنظیمات',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: 'خانه',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.event_note_outlined),
              activeIcon: Icon(Icons.event_note),
              label: 'امتحان',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.quiz_outlined),
              activeIcon: Icon(Icons.quiz),
              label: 'تست',
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================
// صفحه تنظیمات
// =====================================================

class SettingsTab extends StatefulWidget {
  final AppSettings settings;
  const SettingsTab({super.key, required this.settings});

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  String _userName = '';
  String _phone = '';

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _userName = '${prefs.getString('firstName') ?? ''} '
          '${prefs.getString('lastName') ?? ''}'.trim();
      _phone = prefs.getString('phone') ?? '';
    });
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('logged_in', false);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => LoginScreen(settings: widget.settings)),
      (_) => false,
    );
  }

  Future<void> _showAccountDialog() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final first = TextEditingController(text: prefs.getString('firstName') ?? '');
    final last = TextEditingController(text: prefs.getString('lastName') ?? '');
    final phone = TextEditingController(text: prefs.getString('phone') ?? '');
    final nationalId = TextEditingController(text: prefs.getString('nationalId') ?? '');
    final formKey = GlobalKey<FormState>();

    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('ویرایش حساب کاربری'),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: first,
                      decoration: const InputDecoration(labelText: 'نام'),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'نام الزامی است' : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: last,
                      decoration: const InputDecoration(labelText: 'نام خانوادگی'),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'نام خانوادگی الزامی است' : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'شماره تلفن'),
                      validator: (v) => (v != null && RegExp(r'^09\d{9}$').hasMatch(v.trim()))
                          ? null : 'شماره تلفن معتبر نیست',
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: nationalId,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'کد ملی'),
                      validator: (v) => (v != null && RegExp(r'^\d{10}$').hasMatch(v.trim()))
                          ? null : 'کد ملی باید ۱۰ رقم باشد',
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('انصراف'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  await prefs.setString('firstName', first.text.trim());
                  await prefs.setString('lastName', last.text.trim());
                  await prefs.setString('phone', phone.text.trim());
                  await prefs.setString('nationalId', nationalId.text.trim());
                  if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                },
                child: const Text('ذخیره'),
              ),
            ],
          ),
        ),
      );
      if (saved == true) {
        await _loadUser();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('اطلاعات حساب ذخیره شد')),
        );
      }
    } finally {
      first.dispose(); last.dispose(); phone.dispose(); nationalId.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تنظیمات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section('حساب کاربری'),
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppTheme.primary,
                child: Icon(Icons.person, color: Colors.white),
              ),
              title: Text(_userName.isEmpty ? 'کاربر' : _userName),
              subtitle: Text(_phone.isEmpty ? 'مشاهده و ویرایش اطلاعات حساب' : _phone),
              trailing: const Icon(Icons.chevron_left),
              onTap: _showAccountDialog,
            ),
          ),
          const SizedBox(height: 24),
          _section('ظاهر برنامه'),
          SwitchListTile(
            title: const Text('حالت تیره'),
            value: widget.settings.isDarkMode,
            onChanged: widget.settings.setDarkMode,
          ),
          ListTile(
            title: const Text('اندازه متن'),
            subtitle: Slider(
              value: widget.settings.fontSize,
              min: 12, max: 24, divisions: 12,
              label: widget.settings.fontSize.round().toString(),
              onChanged: widget.settings.setFontSize,
            ),
          ),
          const SizedBox(height: 24),
          _section('درباره'),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('نسخه برنامه'),
            subtitle: Text('1.0.0'),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            label: const Text('خروج از حساب'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red,
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8, right: 4),
    child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primary)),
  );
}

// =====================================================
// صفحه خانه (برنامه کلاسی)
// =====================================================

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  static const _days = ['شنبه','یکشنبه','دوشنبه','سه‌شنبه','چهارشنبه','پنجشنبه','جمعه'];
  final List<ClassSlot> _slots = [];
  final _formKey = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _start = TextEditingController();
  final _end = TextEditingController();
  String _day = 'شنبه';
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() {
    _subject.dispose(); _start.dispose(); _end.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final loaded = await readJsonList<ClassSlot>('timetable', ClassSlot.fromJson);
    if (!mounted) return;
    setState(() {
      _slots..clear()..addAll(loaded.where((s) => _days.contains(s.day)));
      _loading = false;
    });
  }

  Future<void> _save() async {
    await writeJsonList<ClassSlot>('timetable', List<ClassSlot>.from(_slots), (s) => s.toJson());
  }

  void _addSlot() {
    if (!_formKey.currentState!.validate()) return;
    final start = timeToMinutes(_start.text);
    final end = timeToMinutes(_end.text);
    if (start == null || end == null || end <= start) {
      _showMessage('ساعت پایان باید بعد از ساعت شروع باشد.');
      return;
    }
    final hasOverlap = _slots.any((slot) {
      if (slot.day != _day) return false;
      final os = timeToMinutes(slot.start);
      final oe = timeToMinutes(slot.end);
      if (os == null || oe == null) return false;
      return start < oe && end > os;
    });
    if (hasOverlap) {
      _showMessage('این ساعت با یکی از کلاس‌های همان روز تداخل دارد.');
      return;
    }
    setState(() {
      _slots.add(ClassSlot(
        day: _day,
        subject: _subject.text.trim(),
        start: _start.text.trim(),
        end: _end.text.trim(),
      ));
      _slots.sort((a, b) {
        final dc = _days.indexOf(a.day).compareTo(_days.indexOf(b.day));
        if (dc != 0) return dc;
        return (timeToMinutes(a.start) ?? 0).compareTo(timeToMinutes(b.start) ?? 0);
      });
      _subject.clear(); _start.clear(); _end.clear();
    });
    _save();
  }

  void _removeSlot(int index) {
    setState(() => _slots.removeAt(index));
    _save();
  }

  void _showMessage(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  String _buildPlan() {
    if (_slots.isEmpty) return 'ابتدا کلاس‌های خود را وارد کنید.';
    final byDay = <String, List<ClassSlot>>{};
    for (final s in _slots) byDay.putIfAbsent(s.day, () => []).add(s);
    final b = StringBuffer('📅 برنامه مطالعه پیشنهادی:\n\n');
    for (final day in _days.where(byDay.containsKey)) {
      b.writeln('• $day:');
      for (final s in byDay[day]!) {
        b.writeln('   - ${s.subject} (${s.start} تا ${s.end})');
      }
      b.writeln('   ⇒ یک ساعت مرور و ۳۰ دقیقه تمرین');
      b.writeln();
    }
    b.writeln('💡 زمان مطالعه آزاد را متناسب با وقت خود تنظیم کنید.');
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('خانه')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('برنامه کلاسی خود را وارد کنید',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        value: _day,
                        decoration: const InputDecoration(labelText: 'روز'),
                        items: _days.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
                        onChanged: (v) { if (v != null) setState(() => _day = v); },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _subject,
                        decoration: const InputDecoration(labelText: 'نام درس'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'نام درس را وارد کنید' : null,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _start,
                              keyboardType: TextInputType.datetime,
                              textDirection: TextDirection.ltr,
                              decoration: const InputDecoration(labelText: 'شروع', hintText: '08:00'),
                              validator: (v) => timeToMinutes(v ?? '') == null ? 'مثل 08:00' : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _end,
                              keyboardType: TextInputType.datetime,
                              textDirection: TextDirection.ltr,
                              decoration: const InputDecoration(labelText: 'پایان', hintText: '09:30'),
                              validator: (v) => timeToMinutes(v ?? '') == null ? 'مثل 09:30' : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _addSlot,
                        icon: const Icon(Icons.add),
                        label: const Text('افزودن به برنامه'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                if (_slots.isNotEmpty) ...[
                  const Text('کلاس‌های ثبت‌شده', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ...List.generate(_slots.length, (i) {
                    final s = _slots[i];
                    return Card(
                      child: ListTile(
                        title: Text(s.subject),
                        subtitle: Text('${s.day} • ${s.start} تا ${s.end}'),
                        trailing: IconButton(
                          tooltip: 'حذف کلاس',
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () => _removeSlot(i),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (ctx) => Directionality(
                        textDirection: TextDirection.rtl,
                        child: AlertDialog(
                          title: const Text('برنامه مطالعه'),
                          content: SingleChildScrollView(child: Text(_buildPlan())),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('بستن')),
                          ],
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.auto_awesome),
                    label: const Text('ساخت برنامه مطالعه'),
                  ),
                ] else
                  const Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: Text('هنوز کلاسی ثبت نکرده‌اید.'),
                  ),
              ],
            ),
    );
  }
}

// =====================================================
// صفحه برنامه امتحانات (با تاریخ شمسی)
// =====================================================

class ExamPlanTab extends StatefulWidget {
  const ExamPlanTab({super.key});
  @override
  State<ExamPlanTab> createState() => _ExamPlanTabState();
}

class _ExamPlanTabState extends State<ExamPlanTab> {
  final List<ExamEntry> _exams = [];
  final _formKey = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _date = TextEditingController();
  final _topics = TextEditingController();
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() {
    _subject.dispose(); _date.dispose(); _topics.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final loaded = await readJsonList<ExamEntry>('exams', ExamEntry.fromJson);
    if (!mounted) return;
    setState(() {
      _exams..clear()..addAll(loaded.where((e) => JalaliDate.tryParse(e.date) != null));
      _loading = false;
    });
  }

  Future<void> _save() async {
    await writeJsonList<ExamEntry>('exams', List<ExamEntry>.from(_exams), (e) => e.toJson());
  }

  void _addExam() {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _exams.add(ExamEntry(
        subject: _subject.text.trim(),
        date: _date.text.trim(),
        topics: _topics.text.trim(),
      ));
      _exams.sort((a, b) =>
          JalaliDate.tryParse(a.date)!.toGregorian()
              .compareTo(JalaliDate.tryParse(b.date)!.toGregorian()));
      _subject.clear(); _date.clear(); _topics.clear();
    });
    _save();
  }

  void _removeExam(int i) {
    setState(() => _exams.removeAt(i));
    _save();
  }

  String _buildExamPlan() {
    if (_exams.isEmpty) return 'ابتدا امتحانات خود را وارد کنید.';
    final sorted = [..._exams]
      ..sort((a, b) => JalaliDate.tryParse(a.date)!.toGregorian()
          .compareTo(JalaliDate.tryParse(b.date)!.toGregorian()));
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    final b = StringBuffer('📚 برنامه مطالعه امتحانات:\n\n');
    for (final e in sorted) {
      final examDate = JalaliDate.tryParse(e.date)!.toGregorian();
      final daysLeft = examDate.difference(todayOnly).inDays;
      final topicCount = e.topics.split(RegExp(r'[,،\n]+'))
          .where((t) => t.trim().isNotEmpty).length;
      b.writeln('• ${e.subject} — ${e.date} (شمسی)');
      if (daysLeft < 0) {
        b.writeln('   این تاریخ گذشته است.');
      } else if (daysLeft == 0) {
        b.writeln('   ⏳ امتحان امروز است.');
      } else {
        b.writeln('   ⏳ $daysLeft روز مانده');
      }
      if (topicCount > 0 && daysLeft >= 0) {
        final perDay = (topicCount / (daysLeft + 1)).ceil();
        b.writeln('   📖 $topicCount مبحث؛ حدود $perDay مبحث در روز');
      }
      b.writeln('   مباحث: ${e.topics}');
      b.writeln();
    }
    b.writeln('💡 هر شب مرور کوتاه مطالب خوانده‌شده را در برنامه قرار دهید.');
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('برنامه‌ریزی امتحان')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('امتحانات و مباحث خود را وارد کنید',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _subject,
                        decoration: const InputDecoration(labelText: 'نام درس'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'نام درس را وارد کنید' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _date,
                        keyboardType: TextInputType.datetime,
                        textDirection: TextDirection.ltr,
                        decoration: const InputDecoration(
                          labelText: 'تاریخ امتحان (شمسی)',
                          hintText: '1405/03/25',
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'تاریخ را وارد کنید';
                          if (JalaliDate.tryParse(v.trim()) == null) {
                            return 'تاریخ شمسی معتبر نیست؛ مانند 1405/03/25';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _topics,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'مباحث (با ویرگول جدا کنید)',
                          hintText: 'فصل ۱، فصل ۲، فصل ۳',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'مباحث را وارد کنید' : null,
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _addExam,
                        icon: const Icon(Icons.add),
                        label: const Text('افزودن امتحان'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                if (_exams.isNotEmpty) ...[
                  const Text('امتحانات ثبت‌شده', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ...List.generate(_exams.length, (i) {
                    final e = _exams[i];
                    return Card(
                      child: ListTile(
                        title: Text(e.subject),
                        subtitle: Text('${e.date}\n${e.topics}'),
                        isThreeLine: true,
                        trailing: IconButton(
                          tooltip: 'حذف امتحان',
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () => _removeExam(i),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (ctx) => Directionality(
                        textDirection: TextDirection.rtl,
                        child: AlertDialog(
                          title: const Text('برنامه امتحانات'),
                          content: SingleChildScrollView(child: Text(_buildExamPlan())),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('بستن')),
                          ],
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.auto_awesome),
                    label: const Text('ساخت برنامه امتحان'),
                  ),
                ] else
                  const Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: Text('هنوز امتحانی ثبت نکرده‌اید.'),
                  ),
              ],
            ),
    );
  }
}

// =====================================================
// صفحه تست‌ساز از PDF
// =====================================================

class QuizTab extends StatefulWidget {
  const QuizTab({super.key});
  @override
  State<QuizTab> createState() => _QuizTabState();
}

class _QuizTabState extends State<QuizTab> {
  String? _pdfText;
  String _fileName = '';
  final _topic = TextEditingController();
  final List<QuizQuestion> _questions = [];
  bool _loading = false;
  int? _selectedOption;
  int _currentQuestion = 0;
  int _correctCount = 0;
  bool _showResult = false;

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  Future<void> _pickPdf() async {
    setState(() => _loading = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) {
        setState(() => _loading = false);
        return;
      }
      final file = result.files.first;
      final bytes = file.bytes;
      if (bytes == null) {
        _msg('فایل خوانده نشد.');
        setState(() => _loading = false);
        return;
      }
      final doc = PdfDocument(inputBytes: bytes);
      final buffer = StringBuffer();
      for (var i = 0; i < doc.pages.count; i++) {
        buffer.writeln(PdfTextExtractor(doc).extractText(startPageIndex: i, endPageIndex: i));
      }
      doc.dispose();
      final text = buffer.toString().trim();
      if (text.isEmpty) {
        _msg('متنی در PDF پیدا نشد (شاید اسکن‌شده باشد).');
        setState(() => _loading = false);
        return;
      }
      setState(() {
        _pdfText = text;
        _fileName = file.name;
        _questions.clear();
        _showResult = false;
        _currentQuestion = 0;
        _correctCount = 0;
        _selectedOption = null;
      });
      _msg('PDF خوانده شد (${text.length} کاراکتر).');
    } catch (e) {
      _msg('خطا در خواندن PDF: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _msg(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  /// تولید تست‌های چهارگزینه‌ای از متن
  void _generateQuestions() {
    if (_pdfText == null || _pdfText!.isEmpty) {
      _msg('ابتدا یک PDF آپلود کنید.');
      return;
    }
    final topic = _topic.text.trim();
    if (topic.isEmpty) {
      _msg('مباحث/کلیدواژه‌ها را وارد کنید (با ویرگول جدا کنید).');
      return;
    }

    // تقسیم متن به جملات
    final sentences = _pdfText!
        .split(RegExp(r'[.!?؟\n]+'))
        .map((s) => s.trim())
        .where((s) => s.length > 20)
        .toList();

    final keywords = topic
        .split(RegExp(r'[,،\n]+'))
        .map((k) => k.trim())
        .where((k) => k.isNotEmpty)
        .toList();

    final qs = <QuizQuestion>[];
    final used = <String>{};

    for (final kw in keywords) {
      // جملاتی که شامل کلیدواژه هستند
      final matched = sentences.where((s) => s.contains(kw)).toList();
      for (final s in matched) {
        if (used.contains(s)) continue;
        used.add(s);

        // ساخت جای خالی
        final blanked = s.replaceFirst(kw, '______');
        final distractors = _pickDistractors(sentences, kw, 3);
        if (distractors.length < 3) continue;

        final options = [kw, ...distractors]..shuffle(Random());
        final correctIndex = options.indexOf(kw);
        qs.add(QuizQuestion(
          question: 'جای خالی را پر کنید:\n$blanked',
          options: options,
          correctIndex: correctIndex,
        ));
        if (qs.length >= 10) break;
      }
      if (qs.length >= 10) break;
    }

    if (qs.isEmpty) {
      _msg('هیچ جمله‌ای شامل کلیدواژه‌های شما پیدا نشد.');
      return;
    }

    setState(() {
      _questions
        ..clear()
        ..addAll(qs);
      _currentQuestion = 0;
      _correctCount = 0;
      _selectedOption = null;
      _showResult = false;
    });
  }

  List<String> _pickDistractors(List<String> sentences, String correct, int count) {
    // کلمات بلند از جملات دیگر به عنوان گزینه نادرست
    final words = <String>{};
    for (final s in sentences) {
      for (final w in s.split(RegExp(r'\s+'))) {
        final clean = w.replaceAll(RegExp(r'[^\w\u0600-\u06FF]'), '');
        if (clean.length >= 3 && clean != correct && !clean.contains(correct)) {
          words.add(clean);
        }
      }
    }
    final list = words.toList()..shuffle(Random());
    return list.take(count).toList();
  }

  void _answer(int index) {
    if (_selectedOption != null) return;
    setState(() {
      _selectedOption = index;
      if (index == _questions[_currentQuestion].correctIndex) {
        _correctCount++;
      }
    });
  }

  void _next() {
    if (_currentQuestion + 1 >= _questions.length) {
      setState(() => _showResult = true);
    } else {
      setState(() {
        _currentQuestion++;
        _selectedOption = null;
      });
    }
  }

  void _reset() {
    setState(() {
      _questions.clear();
      _currentQuestion = 0;
      _correctCount = 0;
      _selectedOption = null;
      _showResult = false;
      _pdfText = null;
      _fileName = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تست از کتاب')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('۱) فایل PDF کتاب را آپلود کنید',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: _pickPdf,
                  icon: const Icon(Icons.upload_file),
                  label: const Text('انتخاب فایل PDF'),
                ),
                if (_fileName.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('فایل: $_fileName',
                        style: const TextStyle(color: Colors.green)),
                  ),
                const SizedBox(height: 24),
                const Text('۲) کلیدواژه‌ها/مباحث را وارد کنید',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: _topic,
                  decoration: const InputDecoration(
                    labelText: 'مباحث (با ویرگول جدا کنید)',
                    hintText: 'فتوسنتز، کلروپلاست، انرژی',
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _generateQuestions,
                  icon: const Icon(Icons.quiz),
                  label: const Text('تولید تست'),
                ),
                const SizedBox(height: 24),
                if (_questions.isNotEmpty && !_showResult) ...[
                  Text(
                    'سوال ${_currentQuestion + 1} از ${_questions.length}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_questions[_currentQuestion].question),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...List.generate(_questions[_currentQuestion].options.length, (i) {
                    final opt = _questions[_currentQuestion].options[i];
                    final isSelected = _selectedOption == i;
                    final isCorrect = i == _questions[_currentQuestion].correctIndex;
                    Color? color;
                    if (_selectedOption != null) {
                      if (isCorrect) color = Colors.green;
                      else if (isSelected) color = Colors.red;
                    }
                    return Card(
                      color: color?.withOpacity(0.15),
                      child: ListTile(
                        title: Text(opt),
                        leading: Radio<int>(
                          value: i,
                          groupValue: _selectedOption,
                          onChanged: _selectedOption == null ? (v) => _answer(i) : null,
                        ),
                        onTap: _selectedOption == null ? () => _answer(i) : null,
                        trailing: _selectedOption != null && isCorrect
                            ? const Icon(Icons.check_circle, color: Colors.green)
                            : (_selectedOption != null && isSelected
                                ? const Icon(Icons.cancel, color: Colors.red)
                                : null),
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: _selectedOption == null ? null : _next,
                    child: Text(_currentQuestion + 1 >= _questions.length
                        ? 'مشاهده نتیجه'
                        : 'سوال بعدی'),
                  ),
                ] else if (_showResult) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Icon(Icons.emoji_events, size: 48, color: Colors.amber),
                          const SizedBox(height: 8),
                          Text(
                            'نتیجه: $_correctCount از ${_questions.length}',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _reset,
                            child: const Text('شروع دوباره'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
