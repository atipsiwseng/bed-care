import 'package:web/web.dart';

AudioContext? _audio;

void playButtonTone(double gain) {
  try {
    final context = _audio ??= AudioContext();
    if (context.state == 'suspended') {
      context.resume();
    }
    final osc = context.createOscillator();
    final amp = context.createGain();
    final now = context.currentTime;
    final level = gain.clamp(0.05, 1.0);
    osc.type = 'sine';
    osc.frequency.setValueAtTime(1320, now);
    amp.gain.setValueAtTime(level, now);
    amp.gain.exponentialRampToValueAtTime(0.001, now + 0.05);
    osc.connect(amp);
    amp.connect(context.destination);
    osc.start(now);
    osc.stop(now + 0.055);
  } catch (_) {}
}
