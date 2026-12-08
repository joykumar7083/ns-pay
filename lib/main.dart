import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';

const MethodChannel nativeBridge = MethodChannel('com.nstopup.ns_pay/native');

const String apiBase = 'https://getway.nstopup.com';

void main() => runApp(const NsPayApp());

class NsPayApp extends StatelessWidget {
  const NsPayApp({super.key});

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF2563EB);
    return MaterialApp(
      title: 'NS-PAY',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: blue,
          surface: const Color(0xFFF7F9FE),
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F9FE),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF7F9FE),
          surfaceTintColor: Colors.transparent,
        ),
      ),
      home: const Gate(),
    );
  }
}

class Gate extends StatefulWidget {
  const Gate({super.key});

  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  String? email;
  String? name;
  bool busy = false;

  Future<void> login(String enteredEmail, String deviceKey) async {
    setState(() => busy = true);
    try {
      final response = await http.post(
        Uri.parse('$apiBase/api/device-connect'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'user_email': enteredEmail.trim(),
          'device_key': deviceKey.trim(),
          'device_ip': 'flutter-device',
        },
      );
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          decoded is Map &&
          decoded['status'].toString() == '1') {
        if (!mounted) return;
        await nativeBridge.invokeMethod<bool>('saveCredentials', {
          'email': enteredEmail.trim(),
          'key': deviceKey.trim(),
        });
        if (!mounted) return;
        setState(() {
          email = enteredEmail.trim();
          name = (decoded['user_name'] ?? 'NS-PAY User').toString();
        });
      } else {
        final message = decoded is Map
            ? (decoded['message'] ?? 'Verification failed').toString()
            : 'Unexpected server response';
        throw Exception(message);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Login failed: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void logout() {
    setState(() {
      email = null;
      name = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (email == null) {
      return LoginScreen(busy: busy, onLogin: login);
    }
    return HomeScreen(
      email: email!,
      name: name ?? 'NS-PAY User',
      onLogout: logout,
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.busy,
    required this.onLogin,
  });

  final bool busy;
  final Future<void> Function(String, String) onLogin;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final keyController = TextEditingController();
  bool obscureKey = true;

  @override
  void dispose() {
    emailController.dispose();
    keyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 76,
                    width: 76,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2563EB), Color(0xFF60A5FA)],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF2563EB).withValues(alpha: 0.2),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_rounded,
                      color: Colors.white,
                      size: 38,
                    ),
                  ),
                  const SizedBox(height: 30),
                  const Text(
                    'Welcome to NS-PAY',
                    style: TextStyle(
                      fontSize: 29,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Securely connect your payment SMS device.',
                    style: TextStyle(
                      color: Colors.blueGrey.shade600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 34),
                  _inputField(
                    label: 'Email address',
                    controller: emailController,
                    icon: Icons.mail_outline,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: keyController,
                    obscureText: obscureKey,
                    decoration: InputDecoration(
                      labelText: 'Device key',
                      prefixIcon: const Icon(Icons.key_rounded),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => obscureKey = !obscureKey),
                        icon: Icon(
                          obscureKey
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 56,
                    child: FilledButton(
                      onPressed: widget.busy
                          ? null
                          : () => widget.onLogin(
                                emailController.text,
                                keyController.text,
                              ),
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: widget.busy
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Connect device',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Center(
                    child: Text(
                      'NS-PAY  •  Secure device connection',
                      style: TextStyle(
                        color: Colors.blueGrey.shade400,
                        fontSize: 12,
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

Widget _inputField({
  required String label,
  required TextEditingController controller,
  required IconData icon,
  TextInputType? keyboardType,
}) {
  return TextField(
    controller: controller,
    keyboardType: keyboardType,
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
    ),
  );
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.email,
    required this.name,
    required this.onLogout,
  });

  final String email;
  final String name;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'NS-PAY',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            onPressed: onLogout,
            tooltip: 'Logout',
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1D4ED8), Color(0xFF60A5FA)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.verified_user_rounded,
                  color: Colors.white,
                  size: 28,
                ),
                const SizedBox(height: 18),
                Text(
                  'Hello, $name',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  email,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 18),
                const Row(
                  children: [
                    Icon(Icons.circle, size: 9, color: Color(0xFF86EFAC)),
                    SizedBox(width: 8),
                    Text(
                      'Device connected',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Overview',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          const InfoTile(
            icon: Icons.sms_rounded,
            title: 'Payment SMS monitoring',
            subtitle:
                'Native SMS monitoring integration is the next migration phase.',
          ),
          const SizedBox(height: 12),
          const InfoTile(
            icon: Icons.cloud_sync_rounded,
            title: 'API endpoint',
            subtitle: 'getway.nstopup.com',
          ),
          const SizedBox(height: 12),
          const InfoTile(
            icon: Icons.security_rounded,
            title: 'Connection security',
            subtitle: 'Device credentials are sent over HTTPS.',
          ),
        ],
      ),
    );
  }
}

class InfoTile extends StatelessWidget {
  const InfoTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EDF5)),
      ),
      child: Row(
        children: [
          Container(
            height: 46,
            width: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: const Color(0xFF2563EB)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.blueGrey.shade600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.email, required this.name, required this.onLogout});
  final String email, name;
  final VoidCallback onLogout;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool monitoring = false;
  bool busy = false;
  List<Map<dynamic, dynamic>> records = [];

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    try {
      final active = await nativeBridge.invokeMethod<bool>('isMonitoring') ?? false;
      final rows = await nativeBridge.invokeListMethod<Map<dynamic, dynamic>>('getSmsRecords') ?? [];
      if (mounted) setState(() { monitoring = active; records = rows; });
    } catch (_) {}
  }

  Future<void> toggleMonitoring() async {
    setState(() => busy = true);
    try {
      if (monitoring) {
        await nativeBridge.invokeMethod<bool>('stopMonitoring');
      } else {
        final granted = await nativeBridge.invokeMethod<bool>('requestSmsPermissions') ?? false;
        if (!granted) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Allow SMS and notification permissions, then tap Start again.')),
          );
          return;
        }
        await nativeBridge.invokeMethod<bool>('startMonitoring');
      }
      await refresh();
    } on PlatformException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Could not change monitoring state')),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> clearRecords() async {
    await nativeBridge.invokeMethod<bool>('clearSmsRecords');
    await refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('NS-PAY', style: TextStyle(fontWeight: FontWeight.w800)),
      actions: [
        IconButton(onPressed: refresh, tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded)),
        IconButton(onPressed: widget.onLogout, tooltip: 'Logout', icon: const Icon(Icons.logout_rounded)),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF1D4ED8), Color(0xFF60A5FA)], begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.verified_user_rounded, color: Colors.white, size: 28),
              const SizedBox(height: 18),
              Text('Hello, ${widget.name}', style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(widget.email, style: TextStyle(color: Colors.white.withValues(alpha: .85))),
              const SizedBox(height: 18),
              Row(children: [
                Icon(Icons.circle, size: 9, color: monitoring ? const Color(0xFF86EFAC) : Colors.orangeAccent),
                const SizedBox(width: 8),
                Text(monitoring ? 'SMS monitoring active' : 'Monitoring stopped', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              ]),
            ]),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 54,
            child: FilledButton.icon(
              onPressed: busy ? null : toggleMonitoring,
              icon: Icon(monitoring ? Icons.pause_circle_outline : Icons.play_circle_outline),
              label: Text(busy ? 'Please wait…' : monitoring ? 'Stop monitoring' : 'Start payment SMS monitoring'),
            ),
          ),
          const SizedBox(height: 22),
          const Text('Overview', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          InfoTile(icon: Icons.sms_rounded, title: 'Payment SMS records', subtitle: '${records.length} saved payment message(s)'),
          const SizedBox(height: 12),
          const InfoTile(icon: Icons.cloud_sync_rounded, title: 'API endpoint', subtitle: 'getway.nstopup.com'),
          const SizedBox(height: 12),
          const InfoTile(icon: Icons.security_rounded, title: 'Privacy', subtitle: 'Only payment-like SMS containing a TrxID/TxnID are processed while monitoring is enabled.'),
          const SizedBox(height: 22),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Recent payment messages', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            TextButton(onPressed: records.isEmpty ? null : clearRecords, child: const Text('Clear')),
          ]),
          if (records.isEmpty)
            const Padding(padding: EdgeInsets.symmetric(vertical: 28), child: Center(child: Text('No payment SMS captured yet.')))
          else
            ...records.map((item) => Card(
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: const CircleAvatar(backgroundColor: Color(0xFFEFF6FF), child: Icon(Icons.receipt_long, color: Color(0xFF2563EB))),
                title: Text((item['sender'] ?? 'Unknown').toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text((item['body'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: Icon(item['synced'] == true ? Icons.cloud_done : Icons.cloud_upload_outlined, color: item['synced'] == true ? Colors.green : Colors.orange),
              ),
            )),
        ],
      ),
    ),
  );
}

class InfoTile extends StatelessWidget {
  const InfoTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EDF5)),
      ),
      child: Row(
        children: [
          Container(
            height: 46,
            width: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: const Color(0xFF2563EB)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.blueGrey.shade600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
