import 'package:bed_care/audio/button_sound.dart';
import 'package:bed_care/audio/press_speech_hook.dart';
import 'package:bed_care/state/app_scope.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

class PatientPressSounds extends StatelessWidget {
  const PatientPressSounds({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    installPressSpeech((x, y) {
      if (!context.mounted) return null;
      return _phrase(context, Offset(x, y), View.of(context).viewId);
    });
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: pressSpeechOnDom
          ? null
          : (event) {
              _onPress(context, event.position, View.of(context).viewId);
            },
      child: child,
    );
  }

  void _onPress(BuildContext context, Offset position, int viewId) {
    final session = SessionScope.of(context);
    final state = AppScope.of(context);
    if (session.phase != SessionPhase.ready || state.caregiverMode) return;
    if (!state.buttonSound || ButtonSound.handledJustNow) return;
    final phrase = _phrase(context, position, viewId);
    if (phrase == null) return;
    ButtonSound.play(state.buttonSoundLevel, phrase: phrase);
  }

  String? _phrase(BuildContext context, Offset position, int viewId) {
    final session = SessionScope.of(context);
    final state = AppScope.of(context);
    if (session.phase != SessionPhase.ready || state.caregiverMode) return null;
    if (!state.buttonSound) return null;
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, position, viewId);
    for (final entry in result.path) {
      final target = entry.target;
      if (target is! RenderSemanticsAnnotations) continue;
      final properties = target.properties;
      final actionable = properties.button == true ||
          properties.onTap != null ||
          properties.toggled != null ||
          properties.checked != null;
      if (!actionable) continue;
      if (properties.enabled == false) return null;
      final label = properties.label?.trim();
      if (label != null && label.isNotEmpty) return _clip(label);
      return _clip(_firstParagraph(target) ?? 'ปุ่ม');
    }
    return null;
  }

  String? _firstParagraph(RenderObject node) {
    String? found;
    void visit(RenderObject current) {
      if (found != null) return;
      if (current is RenderParagraph) {
        final text = current.text.toPlainText().replaceAll(RegExp(r'\s+'), ' ').trim();
        if (text.isNotEmpty) found = text;
        return;
      }
      current.visitChildren(visit);
    }

    visit(node);
    return found;
  }

  String _clip(String text) {
    final compact = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (compact.length <= 48) return compact;
    return compact.substring(0, 48);
  }
}
