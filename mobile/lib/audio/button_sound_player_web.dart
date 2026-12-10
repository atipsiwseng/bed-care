import 'dart:js_interop';

String? Function(double x, double y)? _lookup;

@JS('bedCarePhraseAt')
external set _phraseAt(JSFunction? fn);

@JS('bedCareHear')
external void _hear(JSString text);

void installPressSpeech(String? Function(double x, double y) lookup) {
  _lookup = lookup;
  _phraseAt = ((JSNumber x, JSNumber y) {
    final phrase = _lookup?.call(x.toDartDouble, y.toDartDouble)?.trim();
    if (phrase == null || phrase.isEmpty) return null;
    return phrase.toJS;
  }).toJS;
}

void speakButton(String text, double volume) {
  final spoken = text.trim();
  if (spoken.isEmpty || volume < 0) return;
  try {
    _hear(spoken.toJS);
  } catch (_) {}
}
