import 'package:bed_care/audio/patient_press_sounds.dart';
import 'package:bed_care/config/supabase_config.dart';
import 'package:bed_care/notifications/device_alerts.dart';
import 'package:bed_care/screens/auth/auth_gate.dart';
import 'package:bed_care/state/app_scope.dart';
import 'package:bed_care/state/app_state.dart';
import 'package:bed_care/state/bed_link.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_theme.dart';
import 'package:bed_care/widgets/ios_home_prompt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

@pragma('vm:entry-point')
Future<void> careWatchLoop() => DeviceAlerts.watchLoop();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DeviceAlerts.prepare();
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );
  final state = AppState();
  final link = BedLink(state);
  final session = SessionController(state: state, link: link);
  runApp(BedCareApp(state: state, link: link, session: session));
  await session.start();
}

class BedCareApp extends StatefulWidget {
  const BedCareApp({
    super.key,
    required this.state,
    required this.link,
    required this.session,
  });

  final AppState state;
  final BedLink link;
  final SessionController session;

  @override
  State<BedCareApp> createState() => _BedCareAppState();
}

class _BedCareAppState extends State<BedCareApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  SessionPhase? _phase;

  @override
  void initState() {
    super.initState();
    _phase = widget.session.phase;
    widget.session.addListener(_onSession);
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSession);
    widget.session.dispose();
    widget.link.dispose();
    super.dispose();
  }

  void _onSession() {
    final phase = widget.session.phase;
    final previous = _phase;
    _phase = phase;
    if (phase != SessionPhase.signedOut || previous == null) return;
    if (previous == SessionPhase.signedOut) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = _navigatorKey.currentState;
      if (navigator == null || !navigator.mounted) return;
      navigator.popUntil((route) => route.isFirst);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: widget.state,
      child: SessionScope(
        session: widget.session,
        child: MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'เตียงดูแล',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          locale: const Locale('th'),
          supportedLocales: const [Locale('th'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) {
            final state = AppScope.of(context);
            final scale = state.caregiverMode ? 1.0 : state.displaySize.textScale;
            return IosHomePrompt(
              child: PatientPressSounds(
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(scale),
                    boldText: !state.caregiverMode && scale > 1,
                  ),
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            );
          },
          home: const AuthGate(),
        ),
      ),
    );
  }
}
