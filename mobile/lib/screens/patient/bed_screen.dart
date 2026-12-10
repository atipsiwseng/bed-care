import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/state/app_scope.dart';
import 'package:bed_care/state/app_state.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:bed_care/widgets/caregiver_camera_card.dart';
import 'package:bed_care/widgets/patient_page.dart';
import 'package:bed_care/widgets/soft_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class BedScreen extends StatelessWidget {
  const BedScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final body = ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          if (state.caregiverMode && state.bedCode.isNotEmpty) ...[
            CaregiverCameraCard(bedCode: state.bedCode),
            const SizedBox(height: 16),
          ],
          const Text(
            'เลือกการปรับระดับที่ต้องการ',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: AppColors.muted),
          ),
          const SizedBox(height: 8),
          Text(
            'ครั้งละ ${state.stepDegrees} องศา',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, color: AppColors.navy),
          ),
          const SizedBox(height: 16),
          _AxisControl(
            title: 'หัวเตียง',
            angle: state.headAngle,
            max: AppState.headMax,
            background: AppColors.blueSoft,
            accent: AppColors.blue,
            raiseLabel: 'ยกหัวเตียง',
            lowerLabel: 'ลดหัวเตียง',
            canRaise: state.headAngle < AppState.headMax,
            canLower: state.headAngle > 0,
            onRaise: () => _run(state.raiseHead),
            onLower: () => _run(state.lowerHead),
          ),
          const SizedBox(height: 14),
          _AxisControl(
            title: 'ขาเตียง',
            angle: state.footAngle,
            max: AppState.footMax,
            background: AppColors.drink,
            accent: AppColors.drinkAccent,
            raiseLabel: 'ยกขาเตียง',
            lowerLabel: 'ลดขาเตียง',
            canRaise: state.footAngle < AppState.footMax,
            canLower: state.footAngle > 0,
            onRaise: () => _run(state.raiseFoot),
            onLower: () => _run(state.lowerFoot),
          ),
          const SizedBox(height: 16),
          Opacity(
            opacity: state.headAngle == 0 && state.footAngle == 0 ? 0.4 : 1,
            child: SoftSurface(
              onTap: state.headAngle == 0 && state.footAngle == 0
                  ? null
                  : () => _run(state.lieFlat),
              color: AppColors.blueSoft,
              radius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.bed_rounded, color: AppColors.navy, size: 34),
                  SizedBox(width: 10),
                  Text(
                    'ปรับเป็นท่านอนปกติ',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (state.caregiverMode) ...[
            const SizedBox(height: 16),
            const _PresetCard(),
            const SizedBox(height: 16),
            Text(
              state.linkLabel,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: state.boardOnline ? AppColors.online : AppColors.muted,
              ),
            ),
            const SizedBox(height: 8),
            _StepStepper(
              label: 'ระยะของผู้ดูแล',
              value: state.stepDegrees,
              onChanged: (value) => _changeStep(
                context,
                () => SessionScope.of(context).setCaregiverStep(value),
              ),
            ),
            const SizedBox(height: 8),
            _StepStepper(
              label: 'ระยะของคนไข้ ${state.profileName}',
              value: state.patientStep,
              onChanged: (value) => _changeStep(
                context,
                () => SessionScope.of(context).setPatientStep(value),
              ),
            ),
          ],
        ],
    );
    if (embedded) {
      final title = state.profileName.isEmpty ? 'ปรับเตียง' : state.profileName;
      return SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TabTitle(title: title),
            Expanded(child: body),
          ],
        ),
      );
    }
    return PatientPage(title: 'ปรับเตียง', child: body);
  }

  void _run(bool Function() action) {
    if (action()) {
      HapticFeedback.selectionClick();
    }
  }

  Future<void> _changeStep(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on CareException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    }
  }
}

class _PresetCard extends StatelessWidget {
  const _PresetCard();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return SoftSurface(
      radius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ท่าที่ตั้งไว้',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'หัว ${state.presetHead}° · ขา ${state.presetFoot}°',
            style: const TextStyle(fontSize: 14, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    final moved = state.moveTo(
                      head: state.presetHead,
                      foot: state.presetFoot,
                    );
                    if (!moved && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('เตียงอยู่ท่านี้แล้ว')),
                      );
                    }
                  },
                  child: const Text('ใช้ท่านี้'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _editPreset(context, state),
                  child: const Text('แก้ไข'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _editPreset(BuildContext context, AppState state) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _PresetEditor(
        head: state.presetHead,
        foot: state.presetFoot,
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('บันทึกท่าที่ตั้งไว้แล้ว')),
      );
    }
  }
}

class _PresetEditor extends StatefulWidget {
  const _PresetEditor({required this.head, required this.foot});

  final int head;
  final int foot;

  @override
  State<_PresetEditor> createState() => _PresetEditorState();
}

class _PresetEditorState extends State<_PresetEditor> {
  late int _head = widget.head;
  late int _foot = widget.foot;
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SessionScope.of(context).savePreset(head: _head, foot: _foot);
      if (mounted) Navigator.of(context).pop(true);
    } on CareException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('แก้ท่าที่ตั้งไว้'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PresetStepper(
            label: 'หัวเตียง',
            value: _head,
            max: AppState.headMax,
            onChanged: (value) => setState(() => _head = value),
          ),
          _PresetStepper(
            label: 'ขาเตียง',
            value: _foot,
            max: AppState.footMax,
            onChanged: (value) => setState(() => _foot = value),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: AppColors.emergencyButton)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('ยกเลิก'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'กำลังบันทึก' : 'บันทึก'),
        ),
      ],
    );
  }
}

class _PresetStepper extends StatelessWidget {
  const _PresetStepper({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
          onPressed: value > 0 ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_rounded),
        ),
        Text('$value°'),
        IconButton(
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
  }
}

class _StepStepper extends StatelessWidget {
  const _StepStepper({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 14, color: AppColors.navy),
          ),
        ),
        IconButton(
          onPressed: value > 1 ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_rounded),
        ),
        Text(
          '$value°',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.blue,
          ),
        ),
        IconButton(
          onPressed: value < 10 ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
  }
}

class _AxisControl extends StatelessWidget {
  const _AxisControl({
    required this.title,
    required this.angle,
    required this.max,
    required this.background,
    required this.accent,
    required this.raiseLabel,
    required this.lowerLabel,
    required this.canRaise,
    required this.canLower,
    required this.onRaise,
    required this.onLower,
  });

  final String title;
  final int angle;
  final int max;
  final Color background;
  final Color accent;
  final String raiseLabel;
  final String lowerLabel;
  final bool canRaise;
  final bool canLower;
  final VoidCallback onRaise;
  final VoidCallback onLower;

  @override
  Widget build(BuildContext context) {
    return SoftSurface(
      color: background,
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
              Text(
                '$angle°',
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
            ],
          ),
          Text(
            'สูงสุด $max°',
            style: const TextStyle(fontSize: 14, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _AxisButton(
                  label: raiseLabel,
                  up: true,
                  accent: accent,
                  enabled: canRaise,
                  onTap: onRaise,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _AxisButton(
                  label: lowerLabel,
                  up: false,
                  accent: accent,
                  enabled: canLower,
                  onTap: onLower,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AxisButton extends StatelessWidget {
  const _AxisButton({
    required this.label,
    required this.up,
    required this.accent,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool up;
  final Color accent;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: SizedBox(
        height: 96,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            disabledBackgroundColor: accent,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          onPressed: enabled ? onTap : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _SolidArrow(up: up),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SolidArrow extends StatelessWidget {
  const _SolidArrow({required this.up});

  final bool up;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      height: 28,
      child: CustomPaint(painter: _SolidArrowPainter(up: up)),
    );
  }
}

class _SolidArrowPainter extends CustomPainter {
  const _SolidArrowPainter({required this.up});

  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    final width = size.width;
    final height = size.height;
    final head = height * 0.58;
    final shaft = width * 0.36;
    final left = (width - shaft) / 2;
    final path = Path()
      ..moveTo(width / 2, 0)
      ..lineTo(width, head)
      ..lineTo(left + shaft, head)
      ..lineTo(left + shaft, height)
      ..lineTo(left, height)
      ..lineTo(left, head)
      ..lineTo(0, head)
      ..close();
    if (!up) {
      canvas
        ..translate(0, height)
        ..scale(1, -1);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SolidArrowPainter oldDelegate) {
    return oldDelegate.up != up;
  }
}
