import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';

const MethodChannel nativeBridge = MethodChannel('com.nstopup.ns_pay/native');

const String apiBase = 'https://getway.nstopup.com';

// Premium white iOS 17 palette.
const Color kBg = Color(0xFFF2F2F7); // systemGroupedBackground
const Color kCard = Colors.white;
const Color kLabel = Color(0xFF000000);
const Color kSecondary = Color(0xFF8E8E93); // systemGray
const Color kBlue = Color(0xFF007AFF); // systemBlue
const Color kGreen = Color(0xFF34C759); // systemGreen
const Color kOrange = Color(0xFFFF9500); // systemOrange
const Color kRed = Color(0xFFFF3B30); // systemRed
const Color kFill = Color(0xFFF2F2F7);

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
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kBlue,
          brightness: Brightness.light,
          surface: kCard,
        ),
        scaffoldBackgroundColor: kBg,
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xE6F9F9F9),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
      ),
      home: const SplashGate(),
    );
  }
}

/// iOS-style floating pill toast (frosted dark capsule, auto-dismiss).
void showIosToast(BuildContext context, String message, {IconData? icon}) {
  final overlay = Overlay.of(context);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => _IosToast(
      message: message,
      icon: icon ?? CupertinoIcons.info_circle_fill,
      onDone: () => entry.remove(),
    ),
  );
  overlay.insert(entry);
}

class _IosToast extends StatefulWidget {
  const _IosToast({
    required this.message,
    required this.icon,
    required this.onDone,
  });
  final String message;
  final IconData icon;
  final VoidCallback onDone;

  @override
  State<_IosToast> createState() => _IosToastState();
}

class _IosToastState extends State<_IosToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
  )..forward();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 2600), () async {
      if (!mounted) return;
      await _controller.reverse();
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animation =
        CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    return Positioned(
      top: MediaQuery.of(context).padding.top + 14,
      left: 24,
      right: 24,
      child: IgnorePointer(
        child: FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.6),
              end: Offset.zero,
            ).animate(animation),
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xCC1C1C1E),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(widget.icon, color: Colors.white, size: 18),
                        const SizedBox(width: 9),
                        Flexible(
                          child: Text(
                            widget.message,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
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
    );
  }
}

/// iOS confirmation dialog (CupertinoAlertDialog).
Future<bool> showIosConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showCupertinoDialog<bool>(
    context: context,
    builder: (context) => CupertinoAlertDialog(
      title: Text(title),
      content: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(message),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        CupertinoDialogAction(
          isDestructiveAction: destructive,
          isDefaultAction: !destructive,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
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
    duration: const Duration(milliseconds: 800),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final start = (widget.index * 0.08).clamp(0.0, 0.55);
    final animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, (start + 0.45).clamp(0.0, 1.0),
          curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.08),
          end: Offset.zero,
        ).animate(animation),
        child: widget.child,
      ),
    );
  }
}

/// Pulsing status dot (green when monitoring, orange when stopped).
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
    final color = widget.active ? kGreen : kOrange;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = widget.active ? _controller.value : 0.0;
        return Container(
          height: 10,
          width: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.25 + t * 0.4),
                blurRadius: 5 + t * 9,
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

/// White grouped card with soft iOS shadow.
class GroupedCard extends StatelessWidget {
  const GroupedCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// iOS Settings-style colored icon square.
class IconSquare extends StatelessWidget {
  const IconSquare({super.key, required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      width: 34,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Icon(icon, color: Colors.white, size: 19),
    );
  }
}

/// Shows the full-screen splash video once, then the app gate.
class SplashGate extends StatefulWidget {
  const SplashGate({super.key});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      child: _done
          ? const Gate(key: ValueKey<String>('gate'))
          : SplashScreen(
              key: const ValueKey<String>('splash'),
              onDone: () {
                if (mounted) setState(() => _done = true);
              },
            ),
    );
  }
}

/// Full-screen splash video (with sound). Tap anywhere or Skip to continue;
/// continues automatically when the video ends, after ~10s, or on failure.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  VideoPlayerController? _video;
  bool _ready = false;
  bool _finished = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Hard cap so the splash never blocks the app.
    _timer = Timer(const Duration(seconds: 11), _finish);
    _initVideo();
  }

  Future<void> _initVideo() async {
    final controller = VideoPlayerController.asset('assets/splash.mp4');
    _video = controller;
    controller.addListener(_onVideoTick);
    try {
      await controller.initialize().timeout(const Duration(seconds: 5));
      await controller.setLooping(false);
      await controller.setVolume(1);
      await controller.play();
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      _finish();
    }
  }

  void _onVideoTick() {
    final controller = _video;
    if (controller == null || !controller.value.isInitialized) return;
    final duration = controller.value.duration;
    if (duration > Duration.zero &&
        controller.value.position >=
            duration - const Duration(milliseconds: 250)) {
      _finish();
    }
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _timer?.cancel();
    widget.onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _video?.removeListener(_onVideoTick);
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _video;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _finish,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_ready && controller != null)
              FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: controller.value.size.width,
                  height: controller.value.size.height,
                  child: VideoPlayer(controller),
                ),
              )
            else
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Image.asset(
                    'assets/logo.png',
                    width: 128,
                    height: 128,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) =>
                        const CupertinoActivityIndicator(
                      color: Colors.white,
                      radius: 16,
                    ),
                  ),
                ),
              ),
            Positioned(
              right: 20,
              bottom: MediaQuery.of(context).padding.bottom + 28,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.22),
                    child: InkWell(
                      onTap: _finish,
                      child: const Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        child: Text(
                          'Skip',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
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
        showIosToast(
          context,
          'Login failed: $error',
          icon: CupertinoIcons.exclamationmark_circle_fill,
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
      labelStyle: const TextStyle(color: kSecondary),
      prefixIcon: Icon(icon, color: kSecondary, size: 21),
      suffixIcon: suffix,
      filled: true,
      fillColor: kCard,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: kBlue, width: 1.6),
      ),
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
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FadeSlideIn(
                    index: 0,
                    child: Center(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [
                            BoxShadow(
                              color: kBlue.withValues(alpha: 0.28),
                              blurRadius: 34,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(30),
                          child: Image.asset(
                            'assets/logo.png',
                            width: 104,
                            height: 104,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stack) => Container(
                              width: 104,
                              height: 104,
                              color: kBlue,
                              child: const Icon(
                                CupertinoIcons.creditcard_fill,
                                color: Colors.white,
                                size: 48,
                              ),
                            ),
                          ),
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
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        color: kLabel,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const FadeSlideIn(
                    index: 2,
                    child: Text(
                      'Securely connect your payment SMS device.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: kSecondary, fontSize: 15),
                    ),
                  ),
                  const SizedBox(height: 34),
                  FadeSlideIn(
                    index: 3,
                    child: TextField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      style: const TextStyle(color: kLabel, fontSize: 16),
                      decoration: _decoration(
                        label: 'Email address',
                        icon: CupertinoIcons.mail,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FadeSlideIn(
                    index: 4,
                    child: TextField(
                      controller: keyController,
                      obscureText: obscureKey,
                      style: const TextStyle(color: kLabel, fontSize: 16),
                      decoration: _decoration(
                        label: 'Device key',
                        icon: CupertinoIcons.lock,
                        suffix: IconButton(
                          onPressed: () =>
                              setState(() => obscureKey = !obscureKey),
                          icon: Icon(
                            obscureKey
                                ? CupertinoIcons.eye
                                : CupertinoIcons.eye_slash,
                            color: kSecondary,
                            size: 21,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FadeSlideIn(
                    index: 5,
                    child: SizedBox(
                      height: 56,
                      child: FilledButton(
                        onPressed: widget.busy
                            ? null
                            : () => widget.onLogin(
                                  emailController.text,
                                  keyController.text,
                                ),
                        style: FilledButton.styleFrom(
                          backgroundColor: kBlue,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: widget.busy
                            ? const CupertinoActivityIndicator(
                                color: Colors.white)
                            : const Text(
                                'Connect device',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 17,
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
                        style: TextStyle(color: kSecondary, fontSize: 12),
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

  int get syncedCount => records.where((r) => r['synced'] == true).length;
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
    if (monitoring) {
      final ok = await showIosConfirm(
        context,
        title: 'Stop monitoring?',
        message:
            'Payment SMS will no longer be captured or synced until you turn monitoring back on.',
        confirmLabel: 'Stop',
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    setState(() => busy = true);
    try {
      if (monitoring) {
        await nativeBridge.invokeMethod<bool>('stopMonitoring');
        if (mounted) {
          showIosToast(context, 'Monitoring stopped',
              icon: CupertinoIcons.pause_circle_fill);
        }
      } else {
        final granted =
            await nativeBridge.invokeMethod<bool>('requestSmsPermissions') ??
                false;
        if (!granted) {
          if (mounted) {
            showIosToast(
              context,
              'Allow SMS and notification permissions, then tap Start again.',
              icon: CupertinoIcons.exclamationmark_circle_fill,
            );
          }
          return;
        }
        await nativeBridge.invokeMethod<bool>('startMonitoring');
        if (mounted) {
          showIosToast(context, '24/7 monitoring active',
              icon: CupertinoIcons.checkmark_circle_fill);
        }
      }
      await refresh();
    } on PlatformException catch (e) {
      if (mounted) {
        showIosToast(
          context,
          e.message ?? 'Could not change monitoring state',
          icon: CupertinoIcons.exclamationmark_circle_fill,
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> clearRecords() async {
    final ok = await showIosConfirm(
      context,
      title: 'Clear all records?',
      message: 'All saved payment SMS records on this device will be removed.',
      confirmLabel: 'Clear',
      destructive: true,
    );
    if (!ok) return;
    await nativeBridge.invokeMethod<bool>('clearSmsRecords');
    await refresh();
    if (mounted) {
      showIosToast(context, 'Records cleared',
          icon: CupertinoIcons.trash_fill);
    }
  }

  Future<void> requestBattery() async {
    try {
      await nativeBridge.invokeMethod<bool>('requestBatteryExemption');
    } catch (_) {}
    await refresh();
  }

  Future<void> confirmLogout() async {
    final ok = await showIosConfirm(
      context,
      title: 'Log out?',
      message:
          'Monitoring will stop and saved device credentials will be cleared.',
      confirmLabel: 'Log Out',
      destructive: true,
    );
    if (ok) widget.onLogout();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/logo.png',
                width: 30,
                height: 30,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => const Icon(
                  CupertinoIcons.shield_fill,
                  color: kBlue,
                  size: 26,
                ),
              ),
            ),
            const SizedBox(width: 9),
            const Text(
              'NS-PAY',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
                color: kLabel,
                fontSize: 19,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _syncOnOpen,
            tooltip: 'Sync now',
            icon: const Icon(CupertinoIcons.arrow_2_circlepath,
                color: kBlue, size: 23),
          ),
          IconButton(
            onPressed: confirmLogout,
            tooltip: 'Logout',
            icon: const Icon(CupertinoIcons.square_arrow_right,
                color: kRed, size: 23),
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
          DeveloperTab(active: tab == 2),
        ],
      ),
      bottomNavigationBar: _tabBar(),
    );
  }

  /// Frosted-glass iOS tab bar.
  Widget _tabBar() {
    const items = [
      (CupertinoIcons.house_fill, 'Dashboard'),
      (CupertinoIcons.doc_text_fill, 'Transactions'),
      (CupertinoIcons.person_crop_circle_fill, 'Developer'),
    ];
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.82),
            border: Border(
              top: BorderSide(
                color: Colors.black.withValues(alpha: 0.08),
                width: 0.5,
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => tab = i),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedScale(
                              scale: tab == i ? 1.12 : 1,
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutBack,
                              child: Icon(
                                items[i].$1,
                                size: 25,
                                color: tab == i ? kBlue : kSecondary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              items[i].$2,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: tab == i ? kBlue : kSecondary,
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
      ),
    );
  }

  Widget _dashboard() {
    return RefreshIndicator(
      color: kBlue,
      onRefresh: _syncOnOpen,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        children: [
          const FadeSlideIn(
            index: 0,
            child: Text(
              'Dashboard',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.6,
                color: kLabel,
              ),
            ),
          ),
          const SizedBox(height: 16),
          FadeSlideIn(index: 1, child: _heroCard()),
          const SizedBox(height: 14),
          FadeSlideIn(
            index: 2,
            child: Row(
              children: [
                _statCard('Total', records.length,
                    CupertinoIcons.chat_bubble_text_fill, kBlue),
                const SizedBox(width: 12),
                _statCard('Synced', syncedCount,
                    CupertinoIcons.checkmark_circle_fill, kGreen),
                const SizedBox(width: 12),
                _statCard('Pending', pendingCount,
                    CupertinoIcons.clock_fill, kOrange),
              ],
            ),
          ),
          if (!batteryExempt) ...[
            const SizedBox(height: 14),
            FadeSlideIn(index: 3, child: _batteryCard()),
          ],
          const SizedBox(height: 26),
          const FadeSlideIn(
            index: 4,
            child: Padding(
              padding: EdgeInsets.only(left: 4),
              child: Text(
                'OVERVIEW',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  color: kSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          FadeSlideIn(
            index: 5,
            child: GroupedCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  InfoTile(
                    icon: CupertinoIcons.chat_bubble_text_fill,
                    color: kBlue,
                    title: 'Payment SMS records',
                    subtitle: '${records.length} saved payment message(s)',
                  ),
                  const _Separator(),
                  const InfoTile(
                    icon: CupertinoIcons.arrow_2_circlepath,
                    color: kGreen,
                    title: 'API endpoint',
                    subtitle: 'getway.nstopup.com',
                  ),
                  const _Separator(),
                  const InfoTile(
                    icon: CupertinoIcons.lock_shield_fill,
                    color: Color(0xFF5856D6),
                    title: 'Privacy',
                    subtitle:
                        'Only payment-like SMS containing a TrxID/TxnID are processed while monitoring is enabled.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroCard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A84FF), Color(0xFF0055D4)],
        ),
        boxShadow: [
          BoxShadow(
            color: kBlue.withValues(alpha: 0.32),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(CupertinoIcons.checkmark_shield_fill,
              color: Colors.white, size: 30),
          const SizedBox(height: 16),
          Text(
            'Hello, ${widget.name}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.email,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.82)),
          ),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                color: Colors.white.withValues(alpha: 0.16),
                child: Row(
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
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                    CupertinoSwitch(
                      value: monitoring,
                      onChanged: busy ? null : (_) => toggleMonitoring(),
                      activeTrackColor: kGreen,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'No persistent notification — you only get alerted when a payment SMS arrives.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _batteryCard() {
    return GroupedCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              IconSquare(
                  icon: CupertinoIcons.battery_25_percent, color: kOrange),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  '24/7 Active rakhte battery optimization off koro',
                  style: TextStyle(
                    color: kLabel,
                    fontWeight: FontWeight.w600,
                    fontSize: 15.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Battery optimization on thakle phone app-ke ghum pariye dite pare, payment SMS miss hote pare.',
            style: TextStyle(color: kSecondary, fontSize: 13.5, height: 1.35),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              onPressed: requestBattery,
              style: FilledButton.styleFrom(
                backgroundColor: kOrange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(CupertinoIcons.bolt_fill, size: 19),
              label: const Text(
                'Battery optimization off koro',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard(String label, int value, IconData icon, Color color) {
    return Expanded(
      child: GroupedCard(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
        child: Column(
          children: [
            IconSquare(icon: icon, color: color),
            const SizedBox(height: 10),
            AnimatedCounter(
              value: value,
              style: const TextStyle(
                color: kLabel,
                fontSize: 23,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(color: kSecondary, fontSize: 12.5)),
          ],
        ),
      ),
    );
  }

  Widget _transactions() {
    return RefreshIndicator(
      color: kBlue,
      onRefresh: _syncOnOpen,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Expanded(
                child: Text(
                  'Transactions',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    color: kLabel,
                  ),
                ),
              ),
              CupertinoButton(
                padding: const EdgeInsets.only(bottom: 4),
                onPressed: records.isEmpty ? null : clearRecords,
                child: const Text(
                  'Clear',
                  style: TextStyle(fontSize: 16, color: kRed),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Recent payment messages',
            style: TextStyle(color: kSecondary, fontSize: 14),
          ),
          const SizedBox(height: 16),
          if (records.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Column(
                  children: [
                    Icon(CupertinoIcons.tray, color: kSecondary, size: 46),
                    SizedBox(height: 12),
                    Text(
                      'No payment SMS captured yet.',
                      style: TextStyle(color: kSecondary, fontSize: 15),
                    ),
                  ],
                ),
              ),
            )
          else
            FadeSlideIn(
              index: 0,
              child: GroupedCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < records.length; i++) ...[
                      if (i > 0) const _Separator(indent: 74),
                      _recordRow(records[i]),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _recordRow(Map<dynamic, dynamic> item) {
    final synced = item['synced'] == true;
    final trx = (item['trxid'] ?? '').toString();
    final receivedAt = (item['receivedAt'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconSquare(
            icon: CupertinoIcons.doc_text_fill,
            color: synced ? kGreen : kOrange,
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
                    color: kLabel,
                    fontWeight: FontWeight.w600,
                    fontSize: 15.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  (item['body'] ?? '').toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: kSecondary, fontSize: 13.5, height: 1.3),
                ),
                if (trx.isNotEmpty || receivedAt.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    [
                      if (trx.isNotEmpty) 'TrxID: $trx',
                      if (receivedAt.isNotEmpty) receivedAt,
                    ].join('  •  '),
                    style: const TextStyle(color: kBlue, fontSize: 12.5),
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
                  ? CupertinoIcons.checkmark_circle_fill
                  : CupertinoIcons.clock_fill,
              key: ValueKey<bool>(synced),
              color: synced ? kGreen : kOrange,
              size: 21,
            ),
          ),
        ],
      ),
    );
  }
}

class _Separator extends StatelessWidget {
  const _Separator({this.indent = 62});
  final double indent;

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 0.5,
      thickness: 0.5,
      indent: indent,
      endIndent: 0,
      color: Colors.black.withValues(alpha: 0.08),
    );
  }
}

class InfoTile extends StatelessWidget {
  const InfoTile({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final Color color;
  final String title, subtitle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            IconSquare(icon: icon, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: kLabel,
                      fontWeight: FontWeight.w600,
                      fontSize: 15.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                        color: kSecondary, fontSize: 13.5, height: 1.3),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class DeveloperTab extends StatefulWidget {
  const DeveloperTab({super.key, required this.active});

  /// True only while the Developer tab is the visible tab. The video
  /// autoplays WITH sound while visible and pauses on other tabs.
  final bool active;

  @override
  State<DeveloperTab> createState() => _DeveloperTabState();
}

class _DeveloperTabState extends State<DeveloperTab> {
  VideoPlayerController? _video;
  bool _videoReady = false;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  @override
  void didUpdateWidget(DeveloperTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _applyVisibility();
  }

  Future<void> _initVideo() async {
    final controller = VideoPlayerController.asset('assets/developer.mp4');
    _video = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      if (mounted) setState(() => _videoReady = true);
      await _applyVisibility();
    } catch (_) {
      // Fall back to the profile image header if the video cannot load.
      if (mounted) setState(() => _videoReady = false);
    }
  }

  /// Autoplay with sound while this tab is visible; pause otherwise so
  /// audio never leaks into Dashboard/Transactions.
  Future<void> _applyVisibility() async {
    final controller = _video;
    if (controller == null || !_videoReady) return;
    if (widget.active) {
      await controller.setVolume(_muted ? 0 : 1);
      await controller.play();
    } else {
      await controller.pause();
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
        showIosToast(context, 'Copied: $url',
            icon: CupertinoIcons.doc_on_clipboard_fill);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      children: [
        const FadeSlideIn(
          index: 0,
          child: Text(
            'Developer',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
              color: kLabel,
            ),
          ),
        ),
        const SizedBox(height: 16),
        FadeSlideIn(index: 1, child: _videoHeader()),
        const SizedBox(height: 14),
        FadeSlideIn(
          index: 2,
          child: GroupedCard(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: kBlue, width: 2.5),
                  ),
                  child: const CircleAvatar(
                    radius: 46,
                    backgroundImage: AssetImage('assets/developer.jpg'),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'YUTA 複',
                  style: TextStyle(
                    color: kLabel,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Developer & Creator',
                  style: TextStyle(color: kSecondary, fontSize: 15),
                ),
                const SizedBox(height: 18),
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
        const SizedBox(height: 26),
        const FadeSlideIn(
          index: 3,
          child: _SectionTitle(
            icon: CupertinoIcons.chevron_left_slash_chevron_right,
            title: 'Skills',
          ),
        ),
        const SizedBox(height: 10),
        const FadeSlideIn(
          index: 4,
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
        const SizedBox(height: 24),
        const FadeSlideIn(
          index: 5,
          child: _SectionTitle(
            icon: CupertinoIcons.heart_fill,
            title: 'Hobbies',
          ),
        ),
        const SizedBox(height: 10),
        const FadeSlideIn(
          index: 6,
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
        const SizedBox(height: 24),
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
                      backgroundColor: kBlue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(CupertinoIcons.paperplane_fill, size: 19),
                    label: const Text(
                      'Telegram',
                      style:
                          TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: FilledButton.icon(
                    onPressed: () => _open('https://www.yutadev.cv'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE9E9EB),
                      foregroundColor: kBlue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(CupertinoIcons.globe, size: 19),
                    label: const Text(
                      'yutadev.cv',
                      style:
                          TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const FadeSlideIn(
          index: 8,
          child: Center(
            child: Text(
              'NS-PAY v1.2.0  •  Made by YUTA 複',
              style: TextStyle(color: kSecondary, fontSize: 12.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _videoHeader() {
    final controller = _video;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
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
                    colors: [Colors.transparent, Color(0x99000000)],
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
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 12,
                bottom: 10,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.22),
                      child: IconButton(
                        onPressed: _toggleMute,
                        tooltip: _muted ? 'Sound on' : 'Sound off',
                        icon: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: Icon(
                            _muted
                                ? CupertinoIcons.volume_off
                                : CupertinoIcons.volume_up,
                            key: ValueKey<bool>(_muted),
                            color: Colors.white,
                            size: 21,
                          ),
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

class _DevStat extends StatelessWidget {
  const _DevStat({required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
      decoration: BoxDecoration(
        color: kFill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: kLabel,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: kSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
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
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Row(
        children: [
          Icon(icon, color: kBlue, size: 19),
          const SizedBox(width: 8),
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              color: kSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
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
        color: kCard,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: kBlue,
          fontWeight: FontWeight.w600,
          fontSize: 14.5,
        ),
      ),
    );
  }
}
