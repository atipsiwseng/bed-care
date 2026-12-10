import 'dart:js_interop';

import 'package:web/web.dart';

String? Function(double x, double y)? _lookup;
var _listening = false;
var _lastSpokenAt = 0;
AudioContext? _audio;

void installPressSpeech(String? Function(double x, double y) lookup) {
  _lookup = lookup;
  if (_listening) return;
  _listening = true;
  document.addEventListener(
    'pointerup',
    ((Event event) {
      _onPointerUp(event);
    }).toJS,
    true.toJS,
  );
}

void speakButton(String text, double volume) {
  final spoken = text.trim();
  if (spoken.isEmpty) return;
  final now = DateTime.now().millisecondsSinceEpoch;
  if (now - _lastSpokenAt < 350) return;
  _lastSpokenAt = now;
  _tone(volume);
  _speak(spoken);
}

void _onPointerUp(Event event) {
  if (!event.isA<PointerEvent>()) return;
  final lookup = _lookup;
  if (lookup == null) return;
  final pointer = event as PointerEvent;
  if (pointer.button != 0) return;
  var x = pointer.clientX.toDouble();
  var y = pointer.clientY.toDouble();
  final host = document.querySelector('flutter-view');
  if (host != null) {
    final rect = host.getBoundingClientRect();
    x -= rect.left;
    y -= rect.top;
  }
  final phrase = lookup(x, y);
  if (phrase == null || phrase.trim().isEmpty) return;
  speakButton(phrase, 1);
}

void _tone(double volume) {
  try {
    final context = _audio ??= AudioContext();
    if (context.state == 'suspended') context.resume();
    final osc = context.createOscillator();
    final amp = context.createGain();
    final now = context.currentTime;
    final level = volume.clamp(0.45, 1).toDouble();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(660, now);
    amp.gain.setValueAtTime(level, now);
    amp.gain.linearRampToValueAtTime(0.001, now + 0.14);
    osc.connect(amp);
    amp.connect(context.destination);
    osc.start(now);
    osc.stop(now + 0.15);
  } catch (_) {}
}

void _speak(String text) {
  try {
    final synth = window.speechSynthesis;
    synth.resume();
    final utterance = SpeechSynthesisUtterance(text);
    final thai = _thai(synth);
    if (thai != null) {
      utterance.voice = thai;
      utterance.lang = thai.lang;
    } else {
      utterance.lang = 'th-TH';
    }
    utterance.rate = 0.9;
    utterance.volume = 1;
    final apple = window.navigator.userAgent.contains('iPhone') ||
        window.navigator.userAgent.contains('iPad');
    if (!apple && (synth.speaking || synth.pending)) synth.cancel();
    synth.speak(utterance);
  } catch (_) {}
}

SpeechSynthesisVoice? _thai(SpeechSynthesis synth) {
  final voices = synth.getVoices().toDart;
  for (final voice in voices) {
    if (voice.lang.toLowerCase().startsWith('th')) return voice;
  }
  return null;
}
