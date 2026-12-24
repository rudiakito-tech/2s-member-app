import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'admin_dashboard_shell.dart';
import 'app_config.dart';
import 'auth_page.dart';
import 'dashboard_template.dart';
import 'data_store.dart';
import 'fcm_notification_service.dart';
import 'jp_theme_widgets.dart';
import 'notification_page.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
AppDataController? ctrlForNotifications;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SplashConfig initialSplash = const SplashConfig();
  try {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString('2s_splash_config');
    if (cached != null && cached.isNotEmpty) {
      initialSplash = SplashConfig.fromMap(jsonDecode(cached) as Map<String, dynamic>);
    }
  } catch (_) {}

  // PENGATURAN NAVIGASI HP: Menyatu dengan warna aplikasi & tidak menabrak
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );

  if (AppConfig.useFirebase) {
    await Firebase.initializeApp(options: AppConfig.firebaseAndroidOptions);
  }
  await FcmNotificationService.initialize(onToken: (_) async {});
  FcmNotificationService.foregroundMessages.stream.listen((message) {
    final context = appNavigatorKey.currentContext;
    if (context == null) return;
    final title = message.notification?.title ?? '2S Member';
    final body = message.notification?.body ?? '';
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(body.isEmpty ? title : '$title\n$body'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Buka',
          onPressed: () => openRemoteNotification(context, ctrlForNotifications!, message.data),
        ),
      ),
    );
  });
  runApp(TwoSMemberApp(initialSplash: initialSplash));
}

class TwoSMemberApp extends StatefulWidget {
  final SplashConfig initialSplash;
  const TwoSMemberApp({super.key, required this.initialSplash});
  @override
  State<TwoSMemberApp> createState() => _TwoSMemberAppState();
}

class _TwoSMemberAppState extends State<TwoSMemberApp> {
  late final AppDataController ctrl = AppDataController()..splashConfig = widget.initialSplash;
  bool _splashDone = false;
  bool _skippedToGuest = false;

  @override
  void initState() {
    super.initState();
    ctrlForNotifications = ctrl;
    ctrl.initSession();
    FcmNotificationService.notificationOpenMessages.stream.listen((message) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = appNavigatorKey.currentContext;
        if (context != null) openRemoteNotification(context, ctrl, message.data);
      });
    });
    final initialOpenMessage = FcmNotificationService.initialOpenMessage;
    if (initialOpenMessage != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = appNavigatorKey.currentContext;
        if (context != null) openRemoteNotification(context, ctrl, initialOpenMessage!.data);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        Widget screen;
        if (!_splashDone || !ctrl.isInitialized) {
          screen = SplashScreenPage(
            key: const ValueKey('splash'),
            ctrl: ctrl,
            config: ctrl.splashConfig,
            onComplete: () {
              if (mounted && !_splashDone) setState(() => _splashDone = true);
            },
          );
        } else if (ctrl.isGuest && !_skippedToGuest) {
          screen = AuthPage(
            key: const ValueKey('auth'),
            ctrl: ctrl,
            onSkipToDashboard: () => setState(() => _skippedToGuest = true),
          );
        } else if (ctrl.canUseAdmin) {
          screen = AdminDashboardShell(key: const ValueKey('admin'), ctrl: ctrl);
        } else {
          screen = MainDashboardShell(key: const ValueKey('main'), ctrl: ctrl);
        }

        return MaterialApp(
          navigatorKey: appNavigatorKey,
          debugShowCheckedModeBanner: false,
          title: AppConfig.appName,
          theme: ThemeData(
            useMaterial3: true,
            visualDensity: const VisualDensity(horizontal: -0.5, vertical: -0.5),
            scaffoldBackgroundColor: JpColors.creamBg,
            colorScheme: ColorScheme.fromSeed(seedColor: JpColors.orange, primary: JpColors.navy),
            cardTheme: CardThemeData(
              elevation: 0.5,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
          builder: (context, child) {
            final mediaQuery = MediaQuery.of(context);
            final width = mediaQuery.size.width;

            final double targetScale = width < 360
                ? 0.88
                : (width < 390 ? 0.91 : (width < 420 ? 0.95 : 1.0));

            return MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: TextScaler.linear(targetScale),
              ),
              child: child!,
            );
          },
          home: AnimatedSwitcher(duration: const Duration(milliseconds: 350), child: screen),
        );
      },
    );
  }
}

class SplashScreenPage extends StatefulWidget {
  final AppDataController ctrl;
  final SplashConfig config;
  final VoidCallback onComplete;

  const SplashScreenPage({
    super.key,
    required this.ctrl,
    required this.config,
    required this.onComplete,
  });

  @override
  State<SplashScreenPage> createState() => _SplashScreenPageState();
}

class _SplashScreenPageState extends State<SplashScreenPage> {
  VideoPlayerController? _vc;
  bool _videoReady = false, _videoFailed = false, _timerDone = false, _completed = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    widget.ctrl.addListener(_tryFinish);
    _initMedia();
    _restartTimer();
  }

  @override
  void didUpdateWidget(covariant SplashScreenPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.config.type != widget.config.type || oldWidget.config.mediaUrl != widget.config.mediaUrl) _initMedia();
    if (oldWidget.config.durationSeconds != widget.config.durationSeconds) _restartTimer();
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = Timer(Duration(seconds: widget.config.durationSeconds.clamp(2, 6)), () {
      _timerDone = true;
      _tryFinish();
    });
  }

  void _tryFinish() {
    if (_completed) return;
    if (_timerDone && widget.ctrl.isInitialized) {
      _completed = true;
      widget.onComplete();
    }
  }

  Future<void> _initMedia() async {
    await _vc?.dispose();
    _vc = null;
    if (mounted) setState(() { _videoReady = false; _videoFailed = false; });

    if (widget.config.type == 'video' && widget.config.mediaUrl.isNotEmpty) {
      try {
        final c = VideoPlayerController.networkUrl(Uri.parse(widget.config.mediaUrl));
        _vc = c;
        await c.initialize();
        await c.setVolume(0);
        await c.setLooping(true);
        await c.play();
        if (mounted && _vc == c) setState(() => _videoReady = true);
      } catch (_) {
        if (mounted) setState(() { _videoReady = false; _videoFailed = true; });
      }
    }
  }

  @override
  void dispose() {
    widget.ctrl.removeListener(_tryFinish);
    _timer?.cancel();
    _vc?.dispose();
    super.dispose();
  }

  Widget _defaultSplashBody() => JpBackdrop(
        topFuji: true,
        bottomFuji: true,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(children: const [
              SizedBox(height: 18),
              TwoSMemberLogo(scale: 1.15),
              SizedBox(height: 8),
              Text('Member Lebih Untung, Bersama 2S', style: TextStyle(color: JpColors.navy, fontWeight: FontWeight.w700, fontSize: 13.5)),
              Spacer(),
              JpMascotBadge(bubbleText: 'Nikmati Berbagai Keuntungan Menarik hanya di 2S Member!'),
              Spacer(),
              SizedBox(height: 60),
            ]),
          ),
        ),
      );

  Widget _buildMediaLayer(SplashConfig cfg) {
    if (cfg.type == 'image' && cfg.mediaUrl.isNotEmpty) {
      return Image.network(
        cfg.mediaUrl,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        loadingBuilder: (_, child, p) => p == null ? child : Container(color: JpColors.creamBg, child: const Center(child: CircularProgressIndicator(color: JpColors.orange))),
        errorBuilder: (_, __, ___) => _defaultSplashBody(),
      );
    }
    if (cfg.type == 'video' && cfg.mediaUrl.isNotEmpty) {
      if (_videoFailed) return _defaultSplashBody();
      if (_vc != null && _videoReady) {
        return FittedBox(fit: BoxFit.cover, child: SizedBox(width: _vc!.value.size.width, height: _vc!.value.size.height, child: VideoPlayer(_vc!)));
      }
      return Container(color: JpColors.creamBg, child: const Center(child: CircularProgressIndicator(color: JpColors.orange)));
    }
    return _defaultSplashBody();
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final hasCustom = (cfg.type == 'image' || cfg.type == 'video') && cfg.mediaUrl.isNotEmpty;

    return Scaffold(
      backgroundColor: JpColors.creamBg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _buildMediaLayer(cfg),
          if (hasCustom)
            Positioned(
              top: MediaQuery.of(context).padding.top + 12,
              right: 16,
              child: InkWell(
                onTap: () {
                  if (widget.ctrl.isInitialized && !_completed) {
                    _completed = true;
                    widget.onComplete();
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(20)),
                  child: const Text('Lewati >', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          Positioned(
            left: 28,
            right: 28,
            bottom: 36,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (cfg.title.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(14)),
                    child: Text(cfg.title, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5)),
                  ),
                TweenAnimationBuilder<double>(
                  key: ValueKey(cfg.durationSeconds),
                  tween: Tween(begin: 0.05, end: 1.0),
                  duration: Duration(seconds: cfg.durationSeconds.clamp(2, 6)),
                  curve: Curves.easeOutCubic,
                  builder: (_, val, __) => ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(value: val, minHeight: 7, backgroundColor: Colors.white.withValues(alpha: 0.5), valueColor: const AlwaysStoppedAnimation<Color>(JpColors.orange)),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Memuat aplikasi...',
                  style: TextStyle(color: hasCustom ? Colors.white : JpColors.navyMuted, fontSize: 12, fontStyle: FontStyle.italic, shadows: hasCustom ? const [Shadow(color: Colors.black54, blurRadius: 4)] : null),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
