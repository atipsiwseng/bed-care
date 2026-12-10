import 'package:bed_care/audio/button_sound.dart';
import 'package:bed_care/state/app_scope.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

class PatientPressSounds extends StatelessWidget {
  const PatientPressSounds({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        _onPress(context, event.position, View.of(context).viewId);
      },
      child: child,
    );
  }

  void _onPress(BuildContext context, Offset position, int viewId) {
    final session = SessionScope.of(context);
    final state = AppScope.of(context);
    if (session.phase != SessionPhase.ready || state.caregiverMode) return;
    if (ButtonSound.handledJustNow || !_isButton(position, viewId)) return;
    if (!state.buttonSound) return;
    ButtonSound.play(state.buttonSoundLevel);
  }

  bool _isButton(Offset position, int viewId) {
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, position, viewId);
    for (final entry in result.path) {
      final target = entry.target;
      if (target is! RenderSemanticsAnnotations) continue;
      final properties = target.properties;
      if (properties.enabled == false) continue;
      if (properties.button == true ||
          properties.toggled != null ||
          properties.checked != null) {
        return true;
      }
    }
    return false;
  }
}
