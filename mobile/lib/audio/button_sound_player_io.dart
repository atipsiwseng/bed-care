import 'package:flutter/services.dart';

const _channel = MethodChannel('bed_care/button_sound');

void speakButton(String text, double volume) {
  final spoken = text.trim();
  if (spoken.isEmpty) return;
  _channel.invokeMethod<void>('speak', {
    'text': spoken,
    'volume': volume,
  }).then<void>(
    (_) {},
    onError: (Object _, StackTrace _) {},
  );
}
