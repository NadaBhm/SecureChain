import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';
import 'services/api_service.dart';

void main() => runApp(const SecureChainApp());

class SecureChainApp extends StatelessWidget {
  const SecureChainApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
      title: 'SecureChain',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.blue),
      home: const LoginScreen());
}

void go(BuildContext c, Widget page) =>
    Navigator.push(c, MaterialPageRoute(builder: (_) => page));

Future<void> attempt(BuildContext c, Future<void> Function() action) async {
  try {
    await action();
  } catch (e) {
    if (c.mounted) {
      ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}

Widget page(String title, List<Widget> children) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: ListView(padding: const EdgeInsets.all(20), children: children));

Widget field(TextEditingController c, String label, {bool hide = false}) =>
    Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
            controller: c,
            obscureText: hide,
            decoration: InputDecoration(
                labelText: label, border: const OutlineInputBorder())));

Widget button(String label, VoidCallback onPressed) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: FilledButton(onPressed: onPressed, child: Text(label)));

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
        if (mounted) go(context, const HomeScreen());
      });

  @override
  Widget build(BuildContext context) => page('SecureChain', [
        if (register) field(name, 'Full name'),
        field(email, 'Email'),
        field(password, 'Password', hide: true),
        if (register)
          DropdownButton<String>(
              value: role,
              isExpanded: true,
              items: ['consumer', 'manufacturer', 'supply_chain']
                  .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                  .toList(),
              onChanged: (r) => setState(() => role = r!)),
        button(register ? 'Create account' : 'Login', submit),
        TextButton(
            onPressed: () => setState(() => register = !register),
            child: Text(register ? 'I have an account' : 'Register')),
      ]);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  final name = TextEditingController();
  final description = TextEditingController();
  final code = TextEditingController();

  void open(String value) {
    final id = value.trim().split('/').last;
    if (id.isNotEmpty) go(context, ProductScreen(id));
  }

  @override
  Widget build(BuildContext context) => page('Home (${ApiService.role})', [
        button('Scan QR code', () async {
          final value = await Navigator.push<String>(
              context, MaterialPageRoute(builder: (_) => const ScanScreen()));
          if (value != null && mounted) open(value);
        }),
        field(code, 'Or paste a product ID'),
        button('Open product', () => open(code.text)),
        if (ApiService.role == 'manufacturer') ...[
          const Divider(height: 32),
          field(name, 'Product name'),
          field(description, 'Description and origin'),
          button(
              'Register product',
              () => attempt(context, () async {
                    final p = await ApiService.call('/products/', body: {
                      'name': name.text,
                      'description': description.text
                    });
                    if (mounted) open(p['id']);
                  })),
        ],
      ]);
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
  Map? product, check;
  List events = [];
  String type = 'MANUFACTURING', answer = '';
  final location = TextEditingController();
  final question = TextEditingController(text: 'Summarize the journey');

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() => attempt(context, () async {
        final base = '/products/${widget.id}';
        final p = await ApiService.call(base);
        final e = await ApiService.call('$base/events');
        final v = await ApiService.call('$base/verify');
        if (mounted) {
          setState(() {
            product = p;
            events = e;
            check = v;
          });
        }
      });

  @override
  Widget build(BuildContext context) {
    final status = check?['status'] ?? 'Checking...';
    return page(product?['name'] ?? 'Product', [
      Card(
          color: status == 'VERIFIED'
              ? Colors.green.shade100
              : Colors.orange.shade100,
          child: ListTile(
              title: Text(status, style: const TextStyle(color: Colors.black)),
              subtitle: const Text(
                  'Checks record integrity, not the physical item',
                  style: TextStyle(color: Colors.black87)))),
      Text(product?['description'] ?? ''),
      SelectableText('ID: ${widget.id}'),
      Image.network('${ApiService.baseUrl}/products/${widget.id}/qr',
          height: 220),
      for (final e in events)
        ListTile(
            title: Text('${e['event_type']} - ${e['location'] ?? ''}'),
            subtitle: Text('${e['created_at']}\nTx: ${e['blockchain_tx']}')),
      button('Refresh and verify again', load),
      button(
          'Open PDF report',
          () => attempt(context, () async {
                await launchUrl(
                    Uri.parse(
                        '${ApiService.baseUrl}/products/${widget.id}/report'),
                    mode: LaunchMode.externalApplication);
              })),
      if (ApiService.role != 'consumer') ...[
        const Divider(height: 32),
        DropdownButton<String>(
            value: type,
            isExpanded: true,
            items: [
              'MANUFACTURING',
              'SUPPLIER',
              'TRANSPORTATION',
              'DISTRIBUTION'
            ].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
            onChanged: (t) => setState(() => type = t!)),
        field(location, 'Location'),
        button(
            'Add event',
            () => attempt(context, () async {
                  await ApiService.call('/products/${widget.id}/events',
                      body: {'event_type': type, 'location': location.text});
                  await load();
                })),
      ],
      const Divider(height: 32),
      field(question, 'Ask the assistant'),
      button(
          'Ask',
          () => attempt(context, () async {
                final r = await ApiService.call('/chatbot', body: {
                  'product_id': widget.id,
                  'question': question.text
                });
                if (mounted) {
                  setState(() => answer =
                      '${r['ai_generated'] ? 'AI-generated' : 'Not AI'}: ${r['answer']}');
                }
              })),
      Text(answer),
    ]);
  }
}
