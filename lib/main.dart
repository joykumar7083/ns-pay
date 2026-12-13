import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';

const MethodChannel nativeBridge = MethodChannel('com.nstopup.ns_pay/native');

const String apiBase = 'https://getway.nstopup.com';

// Premium navy / gold palette (matches the developer portfolio theme).
const Color kNavy = Color(0xFF040A16);
const Color kNavyCard = Color(0xFF0B1B33);
const Color kNavyCard2 = Color(0xFF10264A);
const Color kGold = Color(0xFFD4AF37);
const Color kGoldLight = Color(0xFFF1D98A);
const Color kTextDim = Color(0xFF9FB3C8);

void main() => runApp(const NsPayApp());

class NsPayApp extends StatelessWidget {
  const NsPayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NS-PAY',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kGold,
          brightness: Brightness.dark,
          surface: kNavyCard,
        ),
        scaffoldBackgroundColor: kNavy,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: kNavyCard,
          indicatorColor: kGold.withValues(alpha: 0.18),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: states.contains(WidgetState.selected)
                  ? kGoldLight
                  : kTextDim,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? kGoldLight
                  : kTextDim,
            ),
          ),
        ),
      ),
      home: const Gate(),
    );
  }
}

/// Staggered fade + slide-in entrance. [index] controls the stagger order.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final start = (widget.index * 0.09).clamp(0.0, 0.6);
    final animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, (start + 0.4).clamp(0.0, 1.0),
          curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.12),
          end: Offset.zero,
        ).animate(animation),
        child: widget.child,
      ),
    );
  }
}

/// Slowly shifting navy/gold gradient used for hero cards.
class AnimatedGradient extends StatefulWidget {
  const AnimatedGradient({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.radius = 26,
  });
  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  State<AnimatedGradient> createState() => _AnimatedGradientState();
}

class _AnimatedGradientState extends State<AnimatedGradient>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        return Container(
          padding: widget.padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            border: Border.all(color: kGold.withValues(alpha: 0.45)),
            gradient: LinearGradient(
              begin: Alignment(-1 + t, -1),
              end: Alignment(1, 1 - t * 0.6),
              colors: const [
                Color(0xFF0A1F42),
                Color(0xFF12315F),
                Color(0xFF6B5518),
                Color(0xFF0A1F42),
              ],
              stops: [0, 0.45 + t * 0.15, 0.82, 1],
            ),
            boxShadow: [
              BoxShadow(
                color: kGold.withValues(alpha: 0.14 + t * 0.08),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Pulsing status dot (green when monitoring, amber when stopped).
class PulseDot extends StatefulWidget {
  const PulseDot({super.key, required this.active});
  final bool active;

  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.active ? const Color(0xFF4ADE80) : Colors.amber;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = widget.active ? _controller.value : 0.0;
        return Container(
          height: 11,
          width: 11,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.35 + t * 0.45),
                blurRadius: 6 + t * 10,
                spreadRadius: t * 2.5,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Number that counts up with an ease-out curve whenever it changes.
class AnimatedCounter extends StatelessWidget {
  const AnimatedCounter({super.key, required this.value, this.style});
  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${v.round()}', style: style),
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

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final saved =
          await nativeBridge.invokeMapMethod<String, String>('getCredentials');
      final savedEmail = saved?['email'] ?? '';
      final savedKey = saved?['key'] ?? '';
      if (savedEmail.isNotEmpty && savedKey.isNotEmpty && mounted) {
        await login(savedEmail, savedKey);
      }
    } catch (_) {}
  }

  Future<void> login(String enteredEmail, String deviceKey) async {
    setState(() => busy = true);
    try {
      final response = await http.post(
        Uri.parse('$apiBase/api/device-connect'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'user_email': enteredEmail.trim(),
          'device_key': deviceKey.trim(),
          'device_ip':
              await nativeBridge.invokeMethod<String>('getDeviceId') ?? '',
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

  Future<void> logout() async {
    try {
      await nativeBridge.invokeMethod<bool>('logout');
    } catch (_) {}
    if (mounted) {
      setState(() {
        email = null;
        name = null;
      });
    }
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

  InputDecoration _decoration({
    required String label,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: kTextDim),
      prefixIcon: Icon(icon, color: kGold),
      suffixIcon: suffix,
      filled: true,
      fillColor: kNavyCard,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: kGold.withValues(alpha: 0.25)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: kGold, width: 1.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF081A36), kNavy, Color(0xFF120E04)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FadeSlideIn(
                      index: 0,
                      child: Center(
                        child: Container(
                          height: 84,
                          width: 84,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [kGold, Color(0xFF8A6D1F)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(26),
                            boxShadow: [
                              BoxShadow(
                                color: kGold.withValues(alpha: 0.35),
                                blurRadius: 30,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.account_balance_wallet_rounded,
                            color: kNavy,
                            size: 42,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    const FadeSlideIn(
                      index: 1,
                      child: Text(
                        'Welcome to NS-PAY',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const FadeSlideIn(
                      index: 2,
                      child: Text(
                        'Securely connect your payment SMS device.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: kTextDim, fontSize: 15),
                      ),
                    ),
                    const SizedBox(height: 34),
                    FadeSlideIn(
                      index: 3,
                      child: TextField(
                        controller: emailController,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(color: Colors.white),
                        decoration: _decoration(
                          label: 'Email address',
                          icon: Icons.mail_outline,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      index: 4,
                      child: TextField(
                        controller: keyController,
                        obscureText: obscureKey,
                        style: const TextStyle(color: Colors.white),
                        decoration: _decoration(
                          label: 'Device key',
                          icon: Icons.key_rounded,
                          suffix: IconButton(
                            onPressed: () =>
                                setState(() => obscureKey = !obscureKey),
                            icon: Icon(
                              obscureKey
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: kTextDim,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      index: 5,
                      child: SizedBox(
                        height: 58,
                        child: FilledButton(
                          onPressed: widget.busy
                              ? null
                              : () => widget.onLogin(
                                    emailController.text,
                                    keyController.text,
                                  ),
                          style: FilledButton.styleFrom(
                            backgroundColor: kGold,
                            foregroundColor: kNavy,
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
                                    color: kNavy,
                                  ),
                                )
                              : const Text(
                                  'Connect device',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    const FadeSlideIn(
                      index: 6,
                      child: Center(
                        child: Text(
                          'NS-PAY  •  Secure device connection',
                          style: TextStyle(color: kTextDim, fontSize: 12),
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
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.email,
    required this.name,
    required this.onLogout,
  });
  final String email, name;
  final VoidCallback onLogout;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int tab = 0;
  bool monitoring = false;
  bool busy = false;
  bool batteryExempt = true;
  List<Map<dynamic, dynamic>> records = [];

  int get syncedCount =>
      records.where((r) => r['synced'] == true).length;
  int get pendingCount => records.length - syncedCount;

  @override
  void initState() {
    super.initState();
    _syncOnOpen();
  }

  Future<void> _syncOnOpen() async {
    try {
      await nativeBridge.invokeMethod<bool>('syncNow');
    } catch (_) {}
    await refresh();
  }

  Future<void> refresh() async {
    try {
      final active =
          await nativeBridge.invokeMethod<bool>('isMonitoring') ?? false;
      final rows = await nativeBridge
              .invokeListMethod<Map<dynamic, dynamic>>('getSmsRecords') ??
          [];
      var exempt = true;
      try {
        exempt =
            await nativeBridge.invokeMethod<bool>('isBatteryExempt') ?? true;
      } catch (_) {}
      if (mounted) {
        setState(() {
          monitoring = active;
          records = rows;
          batteryExempt = exempt;
        });
      }
    } catch (_) {}
  }

  Future<void> toggleMonitoring() async {
    setState(() => busy = true);
    try {
      if (monitoring) {
        await nativeBridge.invokeMethod<bool>('stopMonitoring');
      } else {
        final granted =
            await nativeBridge.invokeMethod<bool>('requestSmsPermissions') ??
                false;
        if (!granted) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                    'Allow SMS and notification permissions, then tap Start again.'),
              ),
            );
          }
          return;
        }
        await nativeBridge.invokeMethod<bool>('startMonitoring');
      }
      await refresh();
    } on PlatformException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text(e.message ?? 'Could not change monitoring state')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> clearRecords() async {
    await nativeBridge.invokeMethod<bool>('clearSmsRecords');
    await refresh();
  }

  Future<void> requestBattery() async {
    try {
      await nativeBridge.invokeMethod<bool>('requestBatteryExemption');
    } catch (_) {}
    await refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shield_rounded, color: kGold, size: 24),
            SizedBox(width: 8),
            Text(
              'NS-PAY',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
                color: Colors.white,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _syncOnOpen,
            tooltip: 'Sync now',
            icon: const Icon(Icons.sync_rounded, color: kGoldLight),
          ),
          IconButton(
            onPressed: widget.onLogout,
            tooltip: 'Logout',
            icon: const Icon(Icons.logout_rounded, color: kTextDim),
          ),
        ],
      ),
      // IndexedStack keeps each tab's state (and the developer video)
      // alive while switching; entrance animations run per tab.
      body: IndexedStack(
        index: tab,
        children: [
          _dashboard(),
          _transactions(),
          const DeveloperTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_rounded),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_rounded),
            label: 'Transactions',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_rounded),
            label: 'Developer',
          ),
        ],
      ),
    );
  }

  Widget _dashboard() {
    return RefreshIndicator(
      color: kGold,
      onRefresh: _syncOnOpen,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          FadeSlideIn(
            index: 0,
            child: AnimatedGradient(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.verified_user_rounded,
                      color: kGoldLight, size: 30),
                  const SizedBox(height: 16),
                  Text(
                    'Hello, ${widget.name}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(widget.email,
                      style: const TextStyle(color: kTextDim)),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      PulseDot(active: monitoring),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: Text(
                            monitoring
                                ? '24/7 monitoring active'
                                : 'Monitoring stopped',
                            key: ValueKey<bool>(monitoring),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      Switch(
                        value: monitoring,
                        onChanged: busy ? null : (_) => toggleMonitoring(),
                        activeThumbColor: kNavy,
                        activeTrackColor: kGold,
                        inactiveThumbColor: kTextDim,
                        inactiveTrackColor: kNavyCard2,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'No persistent notification — you only get alerted when a payment SMS arrives.',
                    style: TextStyle(color: kTextDim, fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FadeSlideIn(
            index: 1,
            child: Row(
              children: [
                _statCard('Total', records.length, Icons.sms_rounded),
                const SizedBox(width: 12),
                _statCard('Synced', syncedCount, Icons.cloud_done_rounded),
                const SizedBox(width: 12),
                _statCard(
                    'Pending', pendingCount, Icons.cloud_upload_rounded),
              ],
            ),
          ),
          if (!batteryExempt) ...[
            const SizedBox(height: 16),
            FadeSlideIn(
              index: 2,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: kNavyCard,
                  borderRadius: BorderRadius.circular(20),
                  border:
                      Border.all(color: Colors.amber.withValues(alpha: 0.5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.battery_alert_rounded, color: Colors.amber),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '24/7 Active rakhte battery optimization off koro',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Battery optimization on thakle phone app-ke ghum pariye dite pare, payment SMS miss hote pare.',
                      style: TextStyle(color: kTextDim, fontSize: 13),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: requestBattery,
                        style: FilledButton.styleFrom(
                          backgroundColor: kGold,
                          foregroundColor: kNavy,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.bolt_rounded),
                        label: const Text(
                          'Battery optimization off koro',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 22),
          const FadeSlideIn(
            index: 3,
            child: Text(
              'Overview',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 12),
          FadeSlideIn(
            index: 4,
            child: InfoTile(
              icon: Icons.sms_rounded,
              title: 'Payment SMS records',
              subtitle: '${records.length} saved payment message(s)',
            ),
          ),
          const SizedBox(height: 12),
          const FadeSlideIn(
            index: 5,
            child: InfoTile(
              icon: Icons.cloud_sync_rounded,
              title: 'API endpoint',
              subtitle: 'getway.nstopup.com',
            ),
          ),
          const SizedBox(height: 12),
          const FadeSlideIn(
            index: 6,
            child: InfoTile(
              icon: Icons.security_rounded,
              title: 'Privacy',
              subtitle:
                  'Only payment-like SMS containing a TrxID/TxnID are processed while monitoring is enabled.',
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard(String label, int value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
        decoration: BoxDecoration(
          color: kNavyCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kGold.withValues(alpha: 0.22)),
        ),
        child: Column(
          children: [
            Icon(icon, color: kGold, size: 22),
            const SizedBox(height: 8),
            AnimatedCounter(
              value: value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(color: kTextDim, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _transactions() {
    return RefreshIndicator(
      color: kGold,
      onRefresh: _syncOnOpen,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Recent payment messages',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              TextButton(
                onPressed: records.isEmpty ? null : clearRecords,
                child:
                    const Text('Clear', style: TextStyle(color: kGoldLight)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (records.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.inbox_rounded, color: kTextDim, size: 44),
                    SizedBox(height: 12),
                    Text(
                      'No payment SMS captured yet.',
                      style: TextStyle(color: kTextDim),
                    ),
                  ],
                ),
              ),
            )
          else
            for (var i = 0; i < records.length; i++)
              FadeSlideIn(
                index: i > 8 ? 8 : i,
                child: _recordCard(records[i]),
              ),
        ],
      ),
    );
  }

  Widget _recordCard(Map<dynamic, dynamic> item) {
    final synced = item['synced'] == true;
    final trx = (item['trxid'] ?? '').toString();
    final receivedAt = (item['receivedAt'] ?? '').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kNavyCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kGold.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 46,
            width: 46,
            decoration: BoxDecoration(
              color: kNavyCard2,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.receipt_long_rounded, color: kGold),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (item['sender'] ?? 'Unknown').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  (item['body'] ?? '').toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: kTextDim, fontSize: 13),
                ),
                if (trx.isNotEmpty || receivedAt.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    [
                      if (trx.isNotEmpty) 'TrxID: $trx',
                      if (receivedAt.isNotEmpty) receivedAt,
                    ].join('  •  '),
                    style: const TextStyle(color: kGoldLight, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Icon(
              synced
                  ? Icons.cloud_done_rounded
                  : Icons.cloud_upload_outlined,
              key: ValueKey<bool>(synced),
              color: synced ? const Color(0xFF4ADE80) : Colors.amber,
            ),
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
  final String title, subtitle;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: kNavyCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kGold.withValues(alpha: 0.18)),
        ),
        child: Row(
          children: [
            Container(
              height: 46,
              width: 46,
              decoration: BoxDecoration(
                color: kNavyCard2,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: kGold),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(color: kTextDim, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class DeveloperTab extends StatefulWidget {
  const DeveloperTab({super.key});

  @override
  State<DeveloperTab> createState() => _DeveloperTabState();
}

class _DeveloperTabState extends State<DeveloperTab> {
  VideoPlayerController? _video;
  bool _videoReady = false;
  bool _muted = true;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  Future<void> _initVideo() async {
    final controller = VideoPlayerController.asset('assets/developer.mp4');
    _video = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0);
      await controller.play();
      if (mounted) setState(() => _videoReady = true);
    } catch (_) {
      // Fall back to the profile image header if the video cannot load.
      if (mounted) setState(() => _videoReady = false);
    }
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  Future<void> _toggleMute() async {
    final controller = _video;
    if (controller == null || !_videoReady) return;
    setState(() => _muted = !_muted);
    await controller.setVolume(_muted ? 0 : 1);
  }

  Future<void> _open(String url) async {
    try {
      await nativeBridge.invokeMethod<bool>('openUrl', {'url': url});
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: url));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Copied: $url')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        FadeSlideIn(index: 0, child: _videoHeader()),
        const SizedBox(height: 18),
        FadeSlideIn(
          index: 1,
          child: AnimatedGradient(
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: kGold, width: 2),
                  ),
                  child: const CircleAvatar(
                    radius: 44,
                    backgroundImage: AssetImage('assets/developer.jpg'),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'YUTA 複',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Developer & Creator',
                  style: TextStyle(color: kGoldLight, fontSize: 15),
                ),
                const SizedBox(height: 14),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _DevStat(value: '18', label: 'AGE'),
                    SizedBox(width: 12),
                    _DevStat(value: '1-1', label: 'WISH ME'),
                    SizedBox(width: 12),
                    _DevStat(value: 'LV 18', label: 'LEVEL'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const FadeSlideIn(
          index: 2,
          child: _SectionTitle(
            icon: Icons.code_rounded,
            title: 'Skills',
          ),
        ),
        const SizedBox(height: 10),
        const FadeSlideIn(
          index: 3,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _Chip('PHP'),
              _Chip('Laravel'),
              _Chip('Next.js'),
              _Chip('Python'),
              _Chip('Node.js'),
              _Chip('Java'),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const FadeSlideIn(
          index: 4,
          child: _SectionTitle(
            icon: Icons.favorite_rounded,
            title: 'Hobbies',
          ),
        ),
        const SizedBox(height: 10),
        const FadeSlideIn(
          index: 5,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _Chip('Drawing'),
              _Chip('Online Games'),
              _Chip('Travel'),
              _Chip('Coding'),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FadeSlideIn(
          index: 6,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: kNavyCard,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: kGold.withValues(alpha: 0.3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.music_note_rounded, color: kGold, size: 34),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Yuta Music',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Featured app by YUTA',
                        style: TextStyle(color: kTextDim, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.star_rounded, color: kGold),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        FadeSlideIn(
          index: 7,
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: FilledButton.icon(
                    onPressed: () => _open('https://t.me/yuta_005'),
                    style: FilledButton.styleFrom(
                      backgroundColor: kGold,
                      foregroundColor: kNavy,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.send_rounded),
                    label: const Text(
                      'Telegram',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: OutlinedButton.icon(
                    onPressed: () => _open('https://www.yutadev.cv'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: kGoldLight,
                      side: const BorderSide(color: kGold),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.language_rounded),
                    label: const Text(
                      'yutadev.cv',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const FadeSlideIn(
          index: 8,
          child: Center(
            child: Text(
              'NS-PAY v1.1.0  •  Made by YUTA 複',
              style: TextStyle(color: kTextDim, fontSize: 12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _videoHeader() {
    final controller = _video;
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_videoReady && controller != null)
              FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: controller.value.size.width,
                  height: controller.value.size.height,
                  child: VideoPlayer(controller),
                ),
              )
            else
              Image.asset('assets/developer.jpg', fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xCC040A16)],
                  stops: [0.55, 1],
                ),
              ),
            ),
            Positioned(
              left: 16,
              bottom: 14,
              child: Row(
                children: [
                  PulseDot(active: _videoReady),
                  const SizedBox(width: 8),
                  const Text(
                    'DEVELOPER',
                    style: TextStyle(
                      color: kGoldLight,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 12,
              bottom: 10,
              child: Material(
                color: Colors.black.withValues(alpha: 0.45),
                shape: const CircleBorder(),
                child: IconButton(
                  onPressed: _toggleMute,
                  tooltip: _muted ? 'Sound on' : 'Sound off',
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Icon(
                      _muted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      key: ValueKey<bool>(_muted),
                      color: kGoldLight,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DevStat extends StatelessWidget {
  const _DevStat({required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kGold.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: kTextDim, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: kGold, size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: kNavyCard,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: kGold.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: kGoldLight,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
