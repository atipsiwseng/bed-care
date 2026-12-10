import 'dart:js_interop';

import 'package:web/web.dart';

SpeechSynthesisVoice? _thaiVoice;

void speakButton(String text, double volume) {
  final spoken = text.trim();
  if (spoken.isEmpty) return;
  try {
    final synth = window.speechSynthesis;
    synth.resume();
    if (synth.speaking || synth.pending) synth.cancel();
    final utterance = SpeechSynthesisUtterance(spoken);
    utterance.lang = 'th-TH';
    utterance.rate = 0.92;
    utterance.volume = volume.clamp(0, 1).toDouble();
    final voice = _thai(synth);
    if (voice != null) utterance.voice = voice;
    synth.speak(utterance);
  } catch (_) {}
}

SpeechSynthesisVoice? _thai(SpeechSynthesis synth) {
  final cached = _thaiVoice;
  if (cached != null) return cached;
  final voices = synth.getVoices().toDart;
  for (final voice in voices) {
    if (voice.lang.toLowerCase().startsWith('th')) {
      _thaiVoice = voice;
      return voice;
    }
  }
  return null;
}
