import 'dart:js_interop';

import 'package:bed_care/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

@JS('navigator.standalone')
external JSBoolean? get _safariStandalone;

class IosHomePrompt extends StatefulWidget {
  const IosHomePrompt({super.key, required this.child});

  final Widget child;

  @override
  State<IosHomePrompt> createState() => _IosHomePromptState();
}

class _IosHomePromptState extends State<IosHomePrompt> {
  late final bool _offer = _shouldOffer();
  var _open = true;

  bool _shouldOffer() {
    final ua = web.window.navigator.userAgent;
    final iphone = ua.contains('iPhone') || ua.contains('iPad') || ua.contains('iPod');
    final ipadOs = ua.contains('Macintosh') && web.window.navigator.maxTouchPoints > 1;
    if (!iphone && !ipadOs) return false;
    if (web.window.matchMedia('(display-mode: standalone)').matches) return false;
    if (web.window.matchMedia('(display-mode: fullscreen)').matches) return false;
    try {
      if (_safariStandalone?.toDart ?? false) return false;
    } catch (_) {}
    return true;
  }

  bool get _needsSafari {
    final ua = web.window.navigator.userAgent;
    return ua.contains('CriOS') || ua.contains('FxiOS') || ua.contains('EdgiOS');
  }

  @override
  Widget build(BuildContext context) {
    if (!_offer) return widget.child;
    final top = MediaQuery.paddingOf(context).top + 8;
    return Stack(
      children: [
        widget.child,
        Positioned(
          left: 12,
          right: 12,
          top: top,
          child: _open ? _card() : _pill(),
        ),
      ],
    );
  }

  Widget _pill() {
    return Align(
      alignment: Alignment.centerRight,
      child: Material(
        color: AppColors.blue,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => setState(() => _open = true),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(
              'ติดตั้งลงหน้าโฮม',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card() {
    return Material(
      color: Colors.white,
      elevation: 8,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'ติดตั้งลงหน้าโฮม',
              style: TextStyle(
                color: AppColors.navy,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            if (_needsSafari) ...[
              const Text(
                'เปิดลิงก์นี้ใน Safari ก่อน แล้วทำตามขั้นตอนด้านล่าง',
                style: TextStyle(color: AppColors.muted, fontSize: 16, height: 1.35),
              ),
              const SizedBox(height: 8),
            ],
            const Text(
              '1. กดปุ่มแชร์ที่แถบล่าง เป็นสี่เหลี่ยมมีลูกศรชี้ขึ้น\n'
              '2. เลื่อนรายการ แล้วกด เพิ่มไปยังหน้าจอโฮม\n'
              '3. กด เพิ่ม ที่มุมขวาบน',
              style: TextStyle(color: AppColors.muted, fontSize: 17, height: 1.45),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(() => _open = false),
                child: const Text('ไว้ทีหลัง', style: TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
