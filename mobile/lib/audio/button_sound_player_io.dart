import 'package:flutter/services.dart';

const _channel = MethodChannel('bed_care/button_sound');

void playButtonTone(double gain) {
  _channel.invokeMethod<void>('play', {'gain': gain}).then<void>(
    (_) {},
    onError: (Object _, StackTrace _) {},
  );
}
