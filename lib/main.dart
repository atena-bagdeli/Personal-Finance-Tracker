import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:shared_preferences/shared_preferences.dart';

const purple = Color(0xFF6B2FD6), deep = Color(0xFF35227A), lilac = Color(0xFFB9A4F0), bg = Color(0xFFF5F2FE);
const categories = ['خوراک', 'خرید', 'حمل‌ونقل', 'مسکن', 'سایر'];
const shades = [purple, lilac, deep, Color(0xFF9170E8), Color(0xFFD9CDF8)];

// ---------------------------------------------------------------------------
// دوزبانه: فارسی (راست‌به‌چپ) و انگلیسی (چپ‌به‌راست)
// ---------------------------------------------------------------------------
final ValueNotifier<bool> isFa = ValueNotifier(true);

String tr(String fa, String en) => isFa.value ? fa : en;

// کلیدهای داخلی دسته‌ها همان متن فارسی می‌مانند تا داده‌های قبلی خراب نشوند
const _catEn = {
  'خوراک': 'Food',
  'خرید': 'Shopping',
  'حمل‌ونقل': 'Transport',
  'مسکن': 'Housing',
  'سایر': 'Other',
  'درآمد': 'Income',
};
String catName(String key) => isFa.value ? key : (_catEn[key] ?? key);

const _monthsEn = [
  'Farvardin', 'Ordibehesht', 'Khordad', 'Tir', 'Mordad', 'Shahrivar',
  'Mehr', 'Aban', 'Azar', 'Dey', 'Bahman', 'Esfand'
];
const _weekdaysEn = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
];

String money(int v) =>
    '${v < 0 ? '−' : ''}${v.abs().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',')} ${tr('تومان', 'Toman')}';

int parseNumber(String s) {
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(fa[i], '$i');
  }
  return int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  isFa.value = prefs.getString('lang') != 'en'; // پیش‌فرض: فارسی
  runApp(ValueListenableBuilder<bool>(
    valueListenable: isFa,
    builder: (_, fa, __) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: purple, primary: purple),
        scaffoldBackgroundColor: bg,
      ),
      builder: (_, child) => Directionality(
          textDirection: fa ? TextDirection.rtl : TextDirection.ltr, child: child!),
      home: const Home(),
    ),
  ));
}

Future<void> setLang(bool fa) async {
  isFa.value = fa;
  final p = await SharedPreferences.getInstance();
  await p.setString('lang', fa ? 'fa' : 'en');
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  bool loaded = false;
  // tx: {title, amount, income, cat, date} ; inst: {title, amount, day, paid}
  List<Map<String, dynamic>> tx = [], inst = [];
  Map<String, int> budgets = {};

  void _onLang() => setState(() {});

  @override
  void initState() {
    super.initState();
    isFa.addListener(_onLang);
    load();
  }

  @override
  void dispose() {
    isFa.removeListener(_onLang);
    super.dispose();
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('data');
    if (raw != null) {
      final d = jsonDecode(raw);
      tx = List<Map<String, dynamic>>.from(d['tx']);
      inst = List<Map<String, dynamic>>.from(d['inst']);
      budgets = Map<String, int>.from(d['budgets']);
    }
    setState(() => loaded = true);
  }

  Future<void> change(VoidCallback action) async {
    setState(action);
    final p = await SharedPreferences.getInstance();
    await p.setString('data', jsonEncode({'tx': tx, 'inst': inst, 'budgets': budgets}));
  }

  String get monthKey {
    final n = Jalali.now();
    return '${n.year}/${n.month}';
  }

  Iterable<Map<String, dynamic>> get monthTx => tx.where((t) {
        final j = Jalali.fromDateTime(DateTime.parse(t['date']));
        return '${j.year}/${j.month}' == monthKey;
      });

  int total(bool income) =>
      monthTx.where((t) => t['income'] == income).fold(0, (s, t) => s + (t['amount'] as int));

  int spent(String c) => monthTx
      .where((t) => !t['income'] && t['cat'] == c)
      .fold(0, (s, t) => s + (t['amount'] as int));

  Widget box(Widget child) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: purple.withAlpha(20), blurRadius: 24, offset: const Offset(0, 8))],
        ),
        child: child,
      );

  Widget heading(String s) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(s, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
      );

  Widget empty(String s) => box(Center(child: Text(s, style: const TextStyle(color: Colors.grey))));

  Widget row(String title, String sub, String trailing, VoidCallback onDelete) => box(Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(sub, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ]),
        ),
        Text(trailing, style: const TextStyle(fontWeight: FontWeight.bold)),
        IconButton(tooltip: tr('حذف', 'Delete'), icon: const Icon(Icons.close, size: 18), onPressed: onDelete),
      ]));

  static const icons = {
    'خوراک': Icons.restaurant,
    'خرید': Icons.shopping_bag_outlined,
    'حمل‌ونقل': Icons.directions_car_outlined,
    'مسکن': Icons.cottage_outlined,
    'سایر': Icons.category_outlined,
    'درآمد': Icons.south_west,
  };

  Widget pill(String label, int value, IconData icon) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.white.withAlpha(35), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                FittedBox(child: Text(money(value), style: const TextStyle(color: Colors.white, fontSize: 13))),
              ]),
            ),
          ]),
        ),
      );

  Widget action(String label, IconData icon, VoidCallback onTap) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Column(children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(color: const Color(0xFFEAE2FD), borderRadius: BorderRadius.circular(18)),
              child: Icon(icon, color: purple),
            ),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontSize: 12)),
          ]),
        ),
      );

  Widget langButton() => InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => setLang(!isFa.value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
              color: const Color(0xFFEAE2FD), borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.language, size: 18, color: purple),
            const SizedBox(width: 6),
            Text(isFa.value ? 'EN' : 'فارسی',
                style: const TextStyle(fontWeight: FontWeight.bold, color: purple)),
          ]),
        ),
      );

  Widget weekChart() {
    final now = DateTime.now();
    final names = isFa.value
        ? ['د', 'س', 'چ', 'پ', 'ج', 'ش', 'ی']
        : ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final days = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    final values = [
      for (final d in days)
        tx.where((t) {
          final x = DateTime.parse(t['date']);
          return !t['income'] && x.year == d.year && x.month == d.month && x.day == d.day;
        }).fold(0, (s, t) => s + (t['amount'] as int))
    ];
    final top = max(1, values.reduce(max));
    return box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr('هزینه‌ی هفت روز اخیر', 'Spending, last 7 days'),
          style: const TextStyle(fontWeight: FontWeight.bold)),
      Text(money(values.fold(0, (a, b) => a + b)), style: const TextStyle(color: Colors.grey, fontSize: 12)),
      const SizedBox(height: 12),
      SizedBox(
        height: 90,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Container(
                  width: 18,
                  height: 8 + 60 * values[i] / top,
                  decoration: BoxDecoration(
                      color: i == 6 ? purple : lilac, borderRadius: BorderRadius.circular(9)),
                ),
                const SizedBox(height: 4),
                Text(names[days[i].weekday - 1], style: const TextStyle(fontSize: 11)),
              ]),
            ),
        ]),
      ),
    ]));
  }

  String date(String iso) {
    final j = Jalali.fromDateTime(DateTime.parse(iso));
    if (!isFa.value) return '${j.day} ${_monthsEn[j.month - 1]}';
    final f = j.formatter;
    return '${f.d} ${f.mN}';
  }

  List<Widget> homePage() {
    final today = Jalali.now();
    final due = inst.where((i) => i['paid'] != monthKey).toList()
      ..sort((a, b) => (a['day'] as int).compareTo(b['day']));
    return [
      Row(children: [
        const CircleAvatar(backgroundColor: Color(0xFFEAE2FD), child: Icon(Icons.person, color: purple)),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('سلام 👋', 'Hello 👋'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Text(
              isFa.value
                  ? '${today.formatter.wN}، ${today.formatter.d} ${today.formatter.mN}'
                  : '${_weekdaysEn[DateTime.now().weekday - 1]}, ${today.day} ${_monthsEn[today.month - 1]}',
              style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ]),
        const Spacer(),
        langButton(),
      ]),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF8B4DF0), purple, deep]),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [BoxShadow(color: purple.withAlpha(70), blurRadius: 24, offset: const Offset(0, 10))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('مانده‌ی این ماه', 'Balance this month'),
              style: const TextStyle(color: Colors.white70)),
          Text(money(total(true) - total(false)),
              style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),
          Row(children: [
            pill(tr('درآمد', 'Income'), total(true), Icons.south_west),
            const SizedBox(width: 10),
            pill(tr('هزینه', 'Expenses'), total(false), Icons.north_east),
          ]),
        ]),
      ),
      const SizedBox(height: 16),
      Row(children: [
        action(tr('ثبت تراکنش', 'Add transaction'), Icons.add, add),
        action(tr('نمودار', 'Chart'), Icons.pie_chart_outline, () => setState(() => tab = 1)),
        action(tr('بودجه', 'Budget'), Icons.savings_outlined, () => setState(() => tab = 2)),
        action(tr('قسط‌ها', 'Installments'), Icons.event_note_outlined, () => setState(() => tab = 3)),
      ]),
      const SizedBox(height: 16),
      weekChart(),
      if (due.isNotEmpty)
        box(Row(children: [
          const Icon(Icons.notifications_active_outlined, color: purple),
          const SizedBox(width: 10),
          Expanded(
              child: Text(isFa.value
                  ? '${due.first['title']}، روز ${due.first['day']} ماه'
                  : '${due.first['title']}, due on day ${due.first['day']} of the month')),
          Text(money(due.first['amount']), style: const TextStyle(fontWeight: FontWeight.bold)),
        ])),
      heading(tr('تراکنش‌های اخیر', 'Recent transactions')),
      if (tx.isEmpty) empty(tr('هنوز تراکنشی ثبت نشده', 'No transactions yet')),
      for (final t in tx.reversed)
        box(Row(children: [
          CircleAvatar(
              backgroundColor: const Color(0xFFEAE2FD),
              child: Icon(icons[t['income'] ? 'درآمد' : t['cat']], color: purple, size: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t['title'], style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(date(t['date']), style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ]),
          ),
          Text('${t['income'] ? '+' : '−'} ${money(t['amount'])}',
              style: TextStyle(color: t['income'] ? Colors.green.shade700 : deep, fontWeight: FontWeight.bold)),
          IconButton(
              tooltip: tr('حذف', 'Delete'),
              icon: const Icon(Icons.close, size: 16),
              onPressed: () => change(() => tx.remove(t))),
        ])),
    ];
  }

  List<Widget> chartPage() {
    final values = [for (final c in categories) spent(c)];
    final sum = total(false);
    return [
      heading(tr('هزینه‌ی این ماه', 'Spending this month')),
      box(Column(children: [
        SizedBox(
          width: 190,
          height: 190,
          child: CustomPaint(
            painter: Donut(values),
            child: Center(child: Text(money(sum), style: const TextStyle(fontWeight: FontWeight.bold))),
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < categories.length; i++)
          Row(children: [
            CircleAvatar(radius: 5, backgroundColor: shades[i]),
            const SizedBox(width: 8),
            Expanded(child: Text(catName(categories[i]))),
            Text(money(values[i])),
          ]),
      ])),
    ];
  }

  List<Widget> budgetPage() => [
        heading(tr('بودجه‌ی ماهانه', 'Monthly budget')),
        for (final c in categories)
          InkWell(
            onTap: () async {
              final v = await ask(tr('بودجه‌ی ${catName(c)}', 'Budget: ${catName(c)}'),
                  [tr('مبلغ (تومان)', 'Amount (Toman)')]);
              if (v != null) change(() => budgets[c] = parseNumber(v[0]));
            },
            child: box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(catName(c), style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (budgets[c] ?? 0) == 0 ? 0 : min(1.0, spent(c) / budgets[c]!),
                minHeight: 9,
                borderRadius: BorderRadius.circular(9),
                color: spent(c) > (budgets[c] ?? 0) ? Colors.redAccent : purple,
              ),
              const SizedBox(height: 6),
              Text((budgets[c] ?? 0) == 0
                  ? tr('برای تعیین سقف لمس کن', 'Tap to set a limit')
                  : tr('${money(spent(c))} از ${money(budgets[c]!)}',
                      '${money(spent(c))} of ${money(budgets[c]!)}')),
            ])),
          ),
      ];

  List<Widget> instPage() {
    final sorted = [...inst]..sort((a, b) => (a['day'] as int).compareTo(b['day']));
    final today = Jalali.now().day;
    return [
      heading(tr('قسط‌ها', 'Installments')),
      if (inst.isEmpty) empty(tr('با دکمه‌ی + قسط اضافه کن', 'Tap + to add an installment')),
      for (final i in sorted) ...[
        row(
          i['title'],
          i['paid'] == monthKey
              ? tr('این ماه پرداخت شد', 'Paid this month')
              : i['day'] < today
                  ? tr('سررسید گذشته (روز ${i['day']})', 'Overdue (day ${i['day']})')
                  : i['day'] == today
                      ? tr('سررسید امروز است', 'Due today')
                      : tr('${i['day'] - today} روز مانده',
                          '${i['day'] - today} ${i['day'] - today == 1 ? 'day' : 'days'} left'),
          money(i['amount']),
          () => change(() => inst.remove(i)),
        ),
        if (i['paid'] != monthKey)
          TextButton(onPressed: () => change(() => i['paid'] = monthKey), child: Text(tr('پرداخت کردم', 'Mark as paid'))),
      ],
    ];
  }

  Future<List<String>?> ask(String title, List<String> labels) {
    final c = [for (final _ in labels) TextEditingController()];
    return showDialog<List<String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < labels.length; i++)
              TextField(controller: c[i], decoration: InputDecoration(labelText: labels[i])),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('لغو', 'Cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, [for (final x in c) x.text.trim()]),
              child: Text(tr('ذخیره', 'Save'))),
        ],
      ),
    );
  }

  Future<void> add() async {
    if (tab == 3) {
      final v = await ask(tr('قسط جدید', 'New installment'), [
        tr('عنوان', 'Title'),
        tr('مبلغ (تومان)', 'Amount (Toman)'),
        tr('روز سررسید در ماه (۱ تا ۳۱)', 'Due day of the month (1–31)')
      ]);
      if (v == null) return;
      final amount = parseNumber(v[1]), day = parseNumber(v[2]);
      if (v[0].isEmpty || amount <= 0 || day < 1 || day > 31) return warn();
      change(() => inst.add({'title': v[0], 'amount': amount, 'day': day, 'paid': ''}));
      return;
    }
    var kind = 'خوراک';
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(title: Text(tr('نوع تراکنش', 'Transaction type')), children: [
        for (final k in ['درآمد', ...categories])
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, k), child: Text(catName(k))),
      ]),
    );
    if (picked == null) return;
    kind = picked;
    final v = await ask(catName(kind), [tr('عنوان', 'Title'), tr('مبلغ (تومان)', 'Amount (Toman)')]);
    if (v == null) return;
    final amount = parseNumber(v[1]);
    if (v[0].isEmpty || amount <= 0) return warn();
    change(() => tx.add({
          'title': v[0],
          'amount': amount,
          'income': kind == 'درآمد',
          'cat': kind,
          'date': DateTime.now().toIso8601String(),
        }));
  }

  void warn() => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(
          content: Text(tr('عنوان، مبلغ و روز را درست وارد کن', 'Please enter a valid title, amount and day'))));

  @override
  Widget build(BuildContext context) {
    if (!loaded) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final pages = [homePage, chartPage, budgetPage, instPage];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 90), children: pages[tab]()),
          ),
        ),
      ),
      floatingActionButton: tab == 3
          ? FloatingActionButton(
              tooltip: tr('افزودن', 'Add'),
              backgroundColor: purple,
              foregroundColor: Colors.white,
              onPressed: add,
              child: const Icon(Icons.add))
          : null,
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), label: tr('خانه', 'Home')),
          NavigationDestination(icon: const Icon(Icons.pie_chart_outline), label: tr('نمودار', 'Chart')),
          NavigationDestination(icon: const Icon(Icons.savings_outlined), label: tr('بودجه', 'Budget')),
          NavigationDestination(
              icon: const Icon(Icons.event_note_outlined), label: tr('قسط‌ها', 'Installments')),
        ],
      ),
    );
  }
}

class Donut extends CustomPainter {
  Donut(this.values);
  final List<int> values;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(12);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22;
    final sum = values.fold(0, (a, b) => a + b);
    canvas.drawArc(rect, 0, 2 * pi, false, paint..color = bg);
    if (sum == 0) return;
    var start = -pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / sum * 2 * pi;
      canvas.drawArc(rect, start, sweep, false, paint..color = shades[i]);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(Donut old) => true;
}
