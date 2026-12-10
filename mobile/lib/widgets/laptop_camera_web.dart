import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

const laptopCameraAvailable = true;

class LaptopCameraView extends StatefulWidget {
  const LaptopCameraView({super.key, required this.onLive});

  final ValueChanged<bool> onLive;

  @override
  State<LaptopCameraView> createState() => _LaptopCameraViewState();
}

class _LaptopCameraViewState extends State<LaptopCameraView> {
  web.MediaStream? _stream;
  web.HTMLVideoElement? _video;

  @override
  void dispose() {
    final stream = _stream;
    if (stream != null) {
      for (final track in stream.getTracks().toDart) {
        track.stop();
      }
    }
    super.dispose();
  }

  Future<void> _open(Object element) async {
    final video = element as web.HTMLVideoElement;
    _video = video;
    video
      ..autoplay = true
      ..muted = true
      ..playsInline = true;
    video.style
      ..width = '100%'
      ..height = '100%'
      ..objectFit = 'cover'
      ..backgroundColor = '#111827';
    try {
      final stream = await web.window.navigator.mediaDevices
          .getUserMedia(
            web.MediaStreamConstraints(video: true.toJS, audio: false.toJS),
          )
          .toDart;
      if (!mounted) {
        for (final track in stream.getTracks().toDart) {
          track.stop();
        }
        return;
      }
      _stream = stream;
      video.srcObject = stream;
      widget.onLive(true);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final current = _video;
        if (current == null || !mounted) return;
        try {
          await current.play().toDart;
        } catch (_) {}
      });
    } catch (_) {
      if (mounted) widget.onLive(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView.fromTagName(
      tagName: 'video',
      onElementCreated: _open,
    );
  }
}
