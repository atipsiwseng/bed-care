import 'package:bed_care/state/app_scope.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:bed_care/widgets/patient_page.dart';
import 'package:bed_care/widgets/soft_surface.dart';
import 'package:flutter/material.dart';

class HealthScreen extends StatelessWidget {
  const HealthScreen({super.key, this.onEdit});

  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          const TabTitle(
            title: 'ข้อมูลสุขภาพ',
            trailing: _HeartBadge(),
          ),
          Expanded(child: _HealthBody(onEdit: onEdit)),
        ],
      ),
    );
  }
}

class _HealthBody extends StatefulWidget {
  const _HealthBody({this.onEdit});

  final VoidCallback? onEdit;

  @override
  State<_HealthBody> createState() => _HealthBodyState();
}

class _HealthBodyState extends State<_HealthBody> {
  final Map<String, List<int>> _times = {};
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final patientId = AppScope.of(context).patientId;
    if (patientId == null) return;
    SessionScope.of(context).loadMedicineTimes(patientId).then((times) {
      if (!mounted) return;
      setState(() {
        for (final time in times) {
          final minutes = _times.putIfAbsent(time.name, () => []);
          if (!minutes.contains(time.minuteOfDay)) minutes.add(time.minuteOfDay);
          minutes.sort();
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final age = state.profileAge;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        SoftSurface(
          radius: 28,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                state.profileName,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                age == null ? 'ยังไม่ระบุอายุ' : 'อายุ $age ปี',
                style: const TextStyle(fontSize: 14, color: AppColors.muted),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.blueSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  state.bedStatus.isEmpty ? 'ยังไม่ระบุสถานะ' : state.bedStatus,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.blue,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _HealthSection(
          icon: Icons.favorite_rounded,
          color: AppColors.emergencyButton,
          background: Color(0xFFFFE4E4),
          title: 'โรคประจำตัว',
          child: state.conditions.isEmpty
              ? const _EmptyLine('ยังไม่มีรายการ')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final condition in state.conditions)
                      _FactLine(condition),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        _HealthSection(
          icon: Icons.medication_rounded,
          color: AppColors.drinkAccent,
          background: AppColors.drink,
          title: 'ยาที่ใช้ประจำ',
          child: state.medications.isEmpty
              ? const _EmptyLine('ยังไม่มีรายการ')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final item in state.medications)
                      _FactLine(item, detail: _timeLabel(_times[item])),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        _HealthSection(
          icon: Icons.badge_rounded,
          color: AppColors.blue,
          background: AppColors.blueSoft,
          title: 'ข้อมูลผู้ป่วย',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _FactLine(
                'เตียง ${state.bedCode.isEmpty ? 'ยังไม่ระบุ' : state.bedCode}',
              ),
              _FactLine(
                state.bedStatus.isEmpty ? 'ยังไม่ระบุสถานะ' : state.bedStatus,
              ),
              if (state.medicalNotes.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    state.medicalNotes.trim(),
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.45,
                      color: AppColors.navy,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (widget.onEdit != null) ...[
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.blue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: widget.onEdit,
              icon: const Icon(Icons.edit_rounded, color: Colors.white),
              label: const Text(
                'แก้ไข',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _HeartBadge extends StatelessWidget {
  const _HeartBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        color: AppColors.blueSoft,
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.favorite_rounded, color: AppColors.blue, size: 20),
    );
  }
}


class _HealthSection extends StatelessWidget {
  const _HealthSection({
    required this.icon,
    required this.color,
    required this.background,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SoftSurface(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: background,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(left: 50),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _FactLine extends StatelessWidget {
  const _FactLine(this.label, {this.detail});

  final String label;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.navy,
            ),
          ),
          if (detail != null)
            Text(
              detail!,
              style: const TextStyle(fontSize: 16, color: AppColors.muted),
            ),
        ],
      ),
    );
  }
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        label,
        style: const TextStyle(fontSize: 16, color: AppColors.muted),
      ),
    );
  }
}

String _timeLabel(List<int>? minutes) {
  if (minutes == null || minutes.isEmpty) return 'ยังไม่ได้ตั้งเวลา';
  return minutes.map(_clock).join('  ·  ');
}

String _clock(int minute) {
  final hour = (minute ~/ 60).toString().padLeft(2, '0');
  final rest = (minute % 60).toString().padLeft(2, '0');
  return '$hour:$rest น.';
}
