import 'package:bed_care/audio/button_sound_player.dart';
import 'package:bed_care/state/app_state.dart';

abstract final class ButtonSound {
  static DateTime? _handledAt;

  static bool get handledJustNow {
    final at = _handledAt;
    if (at == null) return false;
    return DateTime.now().difference(at) < const Duration(milliseconds: 250);
  }

  static void play(ButtonSoundLevel level, {String phrase = 'เสียงปุ่ม'}) {
    _handledAt = DateTime.now();
    final spoken = phrase.trim();
    speakButton(spoken.isEmpty ? 'เสียงปุ่ม' : spoken, level.gain);
  }
}
