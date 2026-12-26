import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';
import 'services/api_service.dart';

void main() => runApp(const SecureChainApp());

const green = Color(0xFF0F766E);
const stages = ['MANUFACTURING', 'SUPPLIER', 'TRANSPORTATION', 'DISTRIBUTION'];
const stageIcons = [Icons.factory, Icons.handshake, Icons.local_shipping, Icons.store];

class SecureChainApp extends StatelessWidget {
  const SecureChainApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
      title: 'SecureChain',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          colorSchemeSeed: green,
          scaffoldBackgroundColor: const Color(0xFFF4F7F6),
          inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)))),
      home: const LoginScreen());
}

Future<void> attempt(BuildContext c, Future<void> Function() action) async {
  try {
    await action();
  } catch (e) {
    if (c.mounted) {
      ScaffoldMessenger.of(c).showSnackBar(SnackBar(
          content: Text('$e'.replaceFirst('Exception: ', ''))));
    }
  }
}

Widget field(TextEditingController c, String label, IconData icon, {bool hide = false}) =>
    Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
            controller: c,
            obscureText: hide,
            decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon))));

Widget button(String label, IconData icon, VoidCallback onPressed) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label)));

Widget heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 8),
    child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)));

Widget banner(String title, String subtitle, IconData icon, Color color) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
    child: Row(children: [
      Icon(icon, color: Colors.white, size: 40),
      const SizedBox(width: 16),
      Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(
                color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
        Text(subtitle, style: const TextStyle(color: Colors.white)),
      ])),
    ]));

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginState();
}

class _LoginState extends State<LoginScreen> {
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool register = false;
  String role = 'consumer';

  void submit() => attempt(context, () async {
        if (register) {
          await ApiService.call('/auth/register', body: {
            'name': name.text,
            'email': email.text.trim(),
            'password': password.text,
            'role': role
          });
        }
        await ApiService.login(email.text.trim(), password.text);
        if (mounted) {
          Navigator.pushReplacement(
              context, MaterialPageRoute(builder: (_) => const Shell()));
        }
      });

  @override
  Widget build(BuildContext context) => Scaffold(
      body: SafeArea(
          child: Center(
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
        banner('SecureChain', 'Trace every product', Icons.verified_user, green),
        const SizedBox(height: 28),
        if (register) field(name, 'Full name', Icons.person),
        field(email, 'Email', Icons.email),
        field(password, 'Password', Icons.lock, hide: true),
        if (register)
          SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'consumer', label: Text('Consumer')),
                ButtonSegment(value: 'manufacturer', label: Text('Maker')),
                ButtonSegment(value: 'supply_chain', label: Text('Supplier')),
              ],
              selected: {role},
              onSelectionChanged: (s) => setState(() => role = s.first)),
        button(register ? 'Create account' : 'Login', Icons.arrow_forward, submit),
        TextButton(
            onPressed: () => setState(() => register = !register),
            child: Text(register ? 'I already have an account' : 'Create a new account')),
      ]))));
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  List products = [];
  String search = '';
  final name = TextEditingController();
  final description = TextEditingController();
  final code = TextEditingController();
  bool get maker => ApiService.role == 'manufacturer';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() => attempt(context, () async {
        List all = await ApiService.call('/products/');
        if (maker) {
          final part = base64Url.normalize(ApiService.token!.split('.')[1]);
          final me = jsonDecode(utf8.decode(base64Url.decode(part)))['sub'];
          all = all.where((p) => p['manufacturer_id'] == me).toList();
        }
        all.sort((a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'));
        if (mounted) setState(() => products = all);
      });

  Future<void> open(String value) async {
    final id = value.trim().split('/').last;
    if (id.isEmpty) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ProductScreen(id)));
    load();
  }

  Future<void> scan() async {
    final value = await Navigator.push<String>(
        context, MaterialPageRoute(builder: (_) => const ScanScreen()));
    if (value != null && mounted) open(value);
  }

  void newProduct() => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 24, 20, 20 + MediaQuery.of(sheet).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            field(name, 'Product name', Icons.inventory_2),
            field(description, 'Description and origin', Icons.notes),
            button(
                'Register on blockchain',
                Icons.check,
                () => attempt(context, () async {
                      Navigator.pop(sheet);
                      final p = await ApiService.call('/products/',
                          body: {'name': name.text, 'description': description.text});
                      name.clear();
                      description.clear();
                      if (mounted) await open(p['id']);
                    })),
          ])));

  Widget tile(dynamic p) => Card(
      child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.inventory_2)),
          title: Text(p['name']),
          subtitle: Text(p['description'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => open(p['id'])));

  @override
  Widget build(BuildContext context) {
    final found = products
        .where((p) => '${p['name']}'.toLowerCase().contains(search.toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(['SecureChain', 'Products', 'Assistant'][tab]), actions: [
        IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              ApiService.token = null;
              Navigator.pushReplacement(
                  context, MaterialPageRoute(builder: (_) => const LoginScreen()));
            })
      ]),
      body: IndexedStack(index: tab, children: [
        ListView(padding: const EdgeInsets.all(20), children: [
          banner('Welcome', '${products.length} products | ${ApiService.role}',
              Icons.verified_user, green),
          const SizedBox(height: 16),
          button('Scan a QR code', Icons.qr_code_scanner, scan),
          if (maker) button('Register a product', Icons.add, newProduct),
          heading('Find by ID'),
          field(code, 'Product ID', Icons.tag),
          button('Open product', Icons.search, () => open(code.text)),
          heading('Recent products'),
          ...products.take(3).map(tile),
        ]),
        RefreshIndicator(
            onRefresh: load,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              TextField(
                  onChanged: (v) => setState(() => search = v),
                  decoration: const InputDecoration(
                      hintText: 'Search products', prefixIcon: Icon(Icons.search))),
              const SizedBox(height: 10),
              ...found.map(tile),
            ])),
        Assistant(products),
      ]),
      bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) {
            setState(() => tab = i);
            load();
          },
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.inventory_2), label: 'Products'),
            NavigationDestination(icon: Icon(Icons.smart_toy), label: 'Assistant'),
          ]),
    );
  }
}

class Assistant extends StatefulWidget {
  final List products;
  const Assistant(this.products, {super.key});
  @override
  State<Assistant> createState() => _AssistantState();
}

class _AssistantState extends State<Assistant> {
  String? selected;
  bool busy = false;
  final question = TextEditingController();
  final List<(bool, String)> messages = [];

  Future<void> send([String? preset]) async {
    final text = preset ?? question.text.trim();
    if (selected == null || text.length < 2 || busy) return;
    setState(() {
      busy = true;
      messages.add((true, text));
      question.clear();
    });
    await attempt(context, () async {
      final r = await ApiService.call('/chatbot',
          body: {'product_id': selected, 'question': text});
      final label = r['ai_generated'] ? 'AI-generated' : 'Not AI';
      messages.add((false, '${r['answer']}\n\n$label | ${r['verification_status']}'));
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        DropdownButton<String>(
            isExpanded: true,
            hint: const Text('Choose a product'),
            value: widget.products.any((p) => p['id'] == selected) ? selected : null,
            items: widget.products
                .map((p) => DropdownMenuItem<String>(value: p['id'], child: Text(p['name'])))
                .toList(),
            onChanged: (v) => setState(() {
                  selected = v;
                  messages.clear();
                })),
        Wrap(spacing: 8, children: [
          for (final q in ['Summarize the journey', 'What is missing?'])
            ActionChip(label: Text(q), onPressed: () => send(q)),
        ]),
        Expanded(
            child: ListView(children: [
          for (final (mine, text) in messages)
            Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    padding: const EdgeInsets.all(12),
                    constraints: const BoxConstraints(maxWidth: 300),
                    decoration: BoxDecoration(
                        color: mine ? green : Colors.white,
                        borderRadius: BorderRadius.circular(16)),
                    child: Text(text,
                        style: TextStyle(color: mine ? Colors.white : Colors.black87)))),
        ])),
        if (busy) const LinearProgressIndicator(),
        TextField(
            controller: question,
            onSubmitted: (_) => send(),
            decoration: InputDecoration(
                hintText: 'Ask about this product',
                suffixIcon: IconButton(icon: const Icon(Icons.send), onPressed: send))),
      ]));
}

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});
  @override
  State<ScanScreen> createState() => _ScanState();
}

class _ScanState extends State<ScanScreen> {
  bool done = false;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Scan')),
      body: MobileScanner(onDetect: (capture) {
        final value = capture.barcodes.firstOrNull?.rawValue;
        if (done || value == null) return;
        done = true;
        Navigator.pop(context, value);
      }));
}

class ProductScreen extends StatefulWidget {
  final String id;
  const ProductScreen(this.id, {super.key});
  @override
  State<ProductScreen> createState() => _ProductState();
}

class _ProductState extends State<ProductScreen> {
  Map? product;
  List events = [];
  String status = 'CHECKING', type = stages.first;
  final location = TextEditingController();

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() => attempt(context, () async {
        setState(() => status = 'CHECKING');
        final base = '/products/${widget.id}';
        final p = await ApiService.call(base);
        final e = await ApiService.call('$base/events');
        final v = await ApiService.call('$base/verify');
        if (mounted) {
          setState(() {
            product = p;
            events = e;
            status = v['status'];
          });
        }
      });

  @override
  Widget build(BuildContext context) {
    final url = '${ApiService.baseUrl}/products/${widget.id}';
    final color = status == 'VERIFIED'
        ? green
        : status == 'TAMPERED'
            ? Colors.red.shade700
            : Colors.orange.shade800;
    return Scaffold(
        appBar: AppBar(title: Text(product?['name'] ?? 'Product'), actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: load)
        ]),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          banner(status, 'Record integrity check, not proof of the physical item',
              status == 'VERIFIED' ? Icons.verified : Icons.warning, color),
          heading('Details'),
          Text(product?['description'] ?? ''),
          SelectableText('ID: ${widget.id}',
              style: const TextStyle(fontSize: 12, color: Colors.black54)),
          Center(child: Image.network('$url/qr', height: 180)),
          heading('Journey'),
          if (events.isEmpty) const Text('No events recorded yet.'),
          for (final e in events)
            Card(
                child: ListTile(
                    leading: CircleAvatar(
                        child: Icon(stages.contains(e['event_type'])
                            ? stageIcons[stages.indexOf(e['event_type'])]
                            : Icons.circle)),
                    title: Text('${e['event_type']}'),
                    subtitle: Text(
                        '${e['location'] ?? ''}\n${'${e['created_at']}'.split('.').first}\nTx: ${e['blockchain_tx']}'))),
          if (ApiService.role != 'consumer') ...[
            heading('Add an event'),
            DropdownButton<String>(
                value: type,
                isExpanded: true,
                items: stages.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                onChanged: (s) => setState(() => type = s!)),
            field(location, 'Location', Icons.place),
            button(
                'Add event',
                Icons.add,
                () => attempt(context, () async {
                      await ApiService.call('/products/${widget.id}/events',
                          body: {'event_type': type, 'location': location.text});
                      location.clear();
                      await load();
                    })),
          ],
          button(
              'Open PDF report',
              Icons.picture_as_pdf,
              () => attempt(context, () async {
                    await launchUrl(Uri.parse('$url/report'),
                        mode: LaunchMode.externalApplication);
                  })),
        ]));
  }
}
