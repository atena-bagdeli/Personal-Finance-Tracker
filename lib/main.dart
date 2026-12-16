import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:shared_preferences/shared_preferences.dart';

const purple = Color(0xFF6B2FD6), deep = Color(0xFF35227A), lilac = Color(0xFFB9A4F0), bg = Color(0xFFF5F2FE);
const categories = ['خوراک', 'خرید', 'حمل‌ونقل', 'مسکن', 'سایر'];
const shades = [purple, lilac, deep, Color(0xFF9170E8), Color(0xFFD9CDF8)];

String money(int v) =>
    '${v < 0 ? '−' : ''}${v.abs().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',')} تومان';

int parseNumber(String s) {
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(fa[i], '$i');
  }
  return int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
}

void main() => runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: purple, primary: purple),
        scaffoldBackgroundColor: bg,
      ),
      builder: (_, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const Home(),
    ));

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

  @override
  void initState() {
    super.initState();
    load();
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
        IconButton(tooltip: 'حذف', icon: const Icon(Icons.close, size: 18), onPressed: onDelete),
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

  Widget weekChart() {
    final now = DateTime.now();
    const names = ['د', 'س', 'چ', 'پ', 'ج', 'ش', 'ی'];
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
      const Text('هزینه‌ی هفت روز اخیر', style: TextStyle(fontWeight: FontWeight.bold)),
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
    final f = Jalali.fromDateTime(DateTime.parse(iso)).formatter;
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
          const Text('سلام 👋', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Text('${today.formatter.wN}، ${today.formatter.d} ${today.formatter.mN}',
              style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ]),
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
          const Text('مانده‌ی این ماه', style: TextStyle(color: Colors.white70)),
          Text(money(total(true) - total(false)),
              style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),
          Row(children: [
            pill('درآمد', total(true), Icons.south_west),
            const SizedBox(width: 10),
            pill('هزینه', total(false), Icons.north_east),
          ]),
        ]),
      ),
      const SizedBox(height: 16),
      Row(children: [
        action('ثبت تراکنش', Icons.add, add),
        action('نمودار', Icons.pie_chart_outline, () => setState(() => tab = 1)),
        action('بودجه', Icons.savings_outlined, () => setState(() => tab = 2)),
        action('قسط‌ها', Icons.event_note_outlined, () => setState(() => tab = 3)),
      ]),
      const SizedBox(height: 16),
      weekChart(),
      if (due.isNotEmpty)
        box(Row(children: [
          const Icon(Icons.notifications_active_outlined, color: purple),
          const SizedBox(width: 10),
          Expanded(child: Text('${due.first['title']}، روز ${due.first['day']} ماه')),
          Text(money(due.first['amount']), style: const TextStyle(fontWeight: FontWeight.bold)),
        ])),
      heading('تراکنش‌های اخیر'),
      if (tx.isEmpty) empty('هنوز تراکنشی ثبت نشده'),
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
              tooltip: 'حذف',
              icon: const Icon(Icons.close, size: 16),
              onPressed: () => change(() => tx.remove(t))),
        ])),
    ];
  }

  List<Widget> chartPage() {
    final values = [for (final c in categories) spent(c)];
    final sum = total(false);
    return [
      heading('هزینه‌ی این ماه'),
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
            Expanded(child: Text(categories[i])),
            Text(money(values[i])),
          ]),
      ])),
    ];
  }

  List<Widget> budgetPage() => [
        heading('بودجه‌ی ماهانه'),
        for (final c in categories)
          InkWell(
            onTap: () async {
              final v = await ask('بودجه‌ی $c', ['مبلغ (تومان)']);
              if (v != null) change(() => budgets[c] = parseNumber(v[0]));
            },
            child: box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c, style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (budgets[c] ?? 0) == 0 ? 0 : min(1.0, spent(c) / budgets[c]!),
                minHeight: 9,
                borderRadius: BorderRadius.circular(9),
                color: spent(c) > (budgets[c] ?? 0) ? Colors.redAccent : purple,
              ),
              const SizedBox(height: 6),
              Text((budgets[c] ?? 0) == 0
                  ? 'برای تعیین سقف لمس کن'
                  : '${money(spent(c))} از ${money(budgets[c]!)}'),
            ])),
          ),
      ];

  List<Widget> instPage() {
    final sorted = [...inst]..sort((a, b) => (a['day'] as int).compareTo(b['day']));
    final today = Jalali.now().day;
    return [
      heading('قسط‌ها'),
      if (inst.isEmpty) empty('با دکمه‌ی + قسط اضافه کن'),
      for (final i in sorted) ...[
        row(
          i['title'],
          i['paid'] == monthKey
              ? 'این ماه پرداخت شد'
              : i['day'] < today
                  ? 'سررسید گذشته (روز ${i['day']})'
                  : i['day'] == today
                      ? 'سررسید امروز است'
                      : '${i['day'] - today} روز مانده',
          money(i['amount']),
          () => change(() => inst.remove(i)),
        ),
        if (i['paid'] != monthKey)
          TextButton(onPressed: () => change(() => i['paid'] = monthKey), child: const Text('پرداخت کردم')),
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
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('لغو')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, [for (final x in c) x.text.trim()]),
              child: const Text('ذخیره')),
        ],
      ),
    );
  }

  Future<void> add() async {
    if (tab == 3) {
      final v = await ask('قسط جدید', ['عنوان', 'مبلغ (تومان)', 'روز سررسید در ماه (۱ تا ۳۱)']);
      if (v == null) return;
      final amount = parseNumber(v[1]), day = parseNumber(v[2]);
      if (v[0].isEmpty || amount <= 0 || day < 1 || day > 31) return warn();
      change(() => inst.add({'title': v[0], 'amount': amount, 'day': day, 'paid': ''}));
      return;
    }
    var kind = 'خوراک';
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(title: const Text('نوع تراکنش'), children: [
        for (final k in ['درآمد', ...categories])
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, k), child: Text(k)),
      ]),
    );
    if (picked == null) return;
    kind = picked;
    final v = await ask(kind, ['عنوان', 'مبلغ (تومان)']);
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
      .showSnackBar(const SnackBar(content: Text('عنوان، مبلغ و روز را درست وارد کن')));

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
              tooltip: 'افزودن',
              backgroundColor: purple,
              foregroundColor: Colors.white,
              onPressed: add,
              child: const Icon(Icons.add))
          : null,
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'خانه'),
          NavigationDestination(icon: Icon(Icons.pie_chart_outline), label: 'نمودار'),
          NavigationDestination(icon: Icon(Icons.savings_outlined), label: 'بودجه'),
          NavigationDestination(icon: Icon(Icons.event_note_outlined), label: 'قسط‌ها'),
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
