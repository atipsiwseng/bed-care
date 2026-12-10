import 'dart:async';
import 'dart:typed_data';

import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:bed_care/widgets/laptop_camera.dart';
import 'package:bed_care/widgets/soft_surface.dart';
import 'package:flutter/material.dart';

class CaregiverCameraCard extends StatefulWidget {
  const CaregiverCameraCard({super.key, required this.bedCode});

  final String bedCode;

  @override
  State<CaregiverCameraCard> createState() => _CaregiverCameraCardState();
}

class _CaregiverCameraCardState extends State<CaregiverCameraCard> {
  Timer? _timer;
  Uint8List? _frame;
  var _live = false;
  var _busy = false;
  bool? _laptopLive;

  @override
  void initState() {
    super.initState();
    if (laptopCameraAvailable) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void didUpdateWidget(CaregiverCameraCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bedCode != widget.bedCode) {
      _frame = null;
      _live = false;
      _refresh();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted || _busy) return;
    _busy = true;
    try {
      final api = SessionScope.of(context).api;
      final seen = await api.loadCameraSeen(widget.bedCode);
      final fresh = seen != null &&
          DateTime.now().difference(seen) < const Duration(seconds: 8);
      final frame = fresh ? await api.downloadCameraFrame(widget.bedCode) : null;
      if (!mounted) return;
      setState(() {
        _live = fresh && frame != null;
        _frame = _live ? frame : null;
      });
    } finally {
      _busy = false;
    }
  }

  bool get _statusLive => laptopCameraAvailable ? _laptopLive == true : _live;

  String get _status {
    if (!laptopCameraAvailable) return _live ? 'เห็นภาพอยู่' : 'ไม่เห็นภาพ';
    return switch (_laptopLive) {
      true => 'กล้องของเครื่องนี้',
      false => 'เปิดกล้องไม่ได้',
      null => 'กำลังเปิดกล้อง',
    };
  }

  @override
  Widget build(BuildContext context) {
    final frame = _frame;
    return SoftSurface(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'ภาพจากกล้อง',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: ColoredBox(
              color: AppColors.background,
              child: SizedBox(
                height: 220,
                child: laptopCameraAvailable
                    ? LaptopCameraView(
                        onLive: (live) {
                          if (!mounted || _laptopLive == live) return;
                          setState(() => _laptopLive = live);
                        },
                      )
                    : frame == null
                        ? const Center(
                            child: Text(
                              'ไม่เห็นภาพ',
                              style: TextStyle(
                                fontSize: 16,
                                color: AppColors.muted,
                              ),
                            ),
                          )
                        : Image.memory(
                            frame,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            width: double.infinity,
                            height: 220,
                          ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _status,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _statusLive ? AppColors.online : AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}
