import 'package:bed_care/content/patient_profile.dart';
import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/screens/caregiver/care_schedule_screen.dart';
import 'package:bed_care/screens/patient/bed_screen.dart';
import 'package:bed_care/screens/patient/emergency_screen.dart';
import 'package:bed_care/screens/patient/food_screen.dart';
import 'package:bed_care/screens/patient/settings_screen.dart';
import 'package:bed_care/state/app_scope.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:bed_care/widgets/soft_surface.dart';
import 'package:flutter/material.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.caregiver = false});

  final bool caregiver;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: caregiver
                    ? const _PatientSwitcher()
                    : const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            PatientProfile.greeting,
                            style: TextStyle(fontSize: 14, color: AppColors.muted),
                          ),
                          SizedBox(height: 2),
                          _ProfileName(),
                        ],
                      ),
              ),
              if (!caregiver)
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SettingsScreen(),
                        ),
                      );
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.settings_rounded,
                            color: AppColors.navy,
                            size: 20,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'ตั้งค่า',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          if (caregiver) ...[
            const _DayStatusCard(),
            const SizedBox(height: 14),
            const _CareQueue(),
            const SizedBox(height: 18),
          ],
          _HomeActionCard(
            color: AppColors.bed,
            foreground: Colors.white,
            icon: Icons.bed_rounded,
            iconColor: AppColors.blue,
            title: 'ปรับเตียง',
            subtitle: 'ปรับระดับเตียง / ท่านอน',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const BedScreen()),
              );
            },
          ),
          if (caregiver) ...[
            const SizedBox(height: 14),
            _HomeActionCard(
              color: AppColors.blueSoft,
              foreground: AppColors.navy,
              icon: Icons.calendar_month_rounded,
              iconColor: AppColors.blue,
              title: 'ตารางดูแล',
              subtitle: 'ดูกินข้าว พลิกตัว และงานประจำวัน',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CareScheduleScreen(),
                  ),
                );
              },
            ),
          ],
          if (!caregiver) ...[
          const SizedBox(height: 14),
          _HomeActionCard(
            color: AppColors.food,
            foreground: AppColors.navy,
            icon: Icons.restaurant_rounded,
            iconColor: AppColors.foodAccent,
            title: 'อาหาร',
            subtitle: 'กดเลือกเมนูแล้วกดสั่ง',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const FoodScreen()),
              );
            },
          ),
          const SizedBox(height: 14),
          _HomeActionCard(
            color: AppColors.emergency,
            foreground: AppColors.navy,
            icon: Icons.sos_rounded,
            iconColor: AppColors.emergencyButton,
            title: 'ขอความช่วยเหลือ',
            subtitle: 'กดแล้วส่งถึงผู้ดูแล',
            onTap: () => confirmEmergency(context),
          ),
          ],
        ],
      ),
    );
  }
}

class _ProfileName extends StatelessWidget {
  const _ProfileName();

  @override
  Widget build(BuildContext context) {
    final name = AppScope.of(context).profileName;
    return Text(
      name.isEmpty ? 'คนไข้' : name,
      style: const TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: AppColors.navy,
      ),
    );
  }
}

class _PatientSwitcher extends StatelessWidget {
  const _PatientSwitcher();

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final name = AppScope.of(context).profileName;
    final many = session.patients.length > 1;
    return InkWell(
      onTap: many ? () => _choose(context, session) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'คนไข้ที่ดูแลอยู่',
            style: TextStyle(fontSize: 14, color: AppColors.muted),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Flexible(
                child: Text(
                  name.isEmpty ? 'คนไข้' : name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: AppColors.navy,
                  ),
                ),
              ),
              if (many) ...[
                const SizedBox(width: 4),
                const Icon(Icons.expand_more_rounded, color: AppColors.navy),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _choose(BuildContext context, SessionController session) async {
    final picked = await showDialog<PatientRecord>(
      context: context,
      builder: (dialogContext) {
        return SimpleDialog(
          title: const Text('เลือกคนไข้'),
          children: [
            for (final patient in session.patients)
              SimpleDialogOption(
                onPressed: () => Navigator.of(dialogContext).pop(patient),
                child: Text(patient.fullName),
              ),
          ],
        );
      },
    );
    if (picked != null) await session.selectPatient(picked);
  }
}

class _DayStatusCard extends StatelessWidget {
  const _DayStatusCard();

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final today = _todayKey();
    final current = session.dayStatusOn == today ? session.dayStatus : null;
    final label = switch (current) {
      'ok' => 'ปกติ',
      'watch' => 'ต้องเฝ้า',
      'bad' => 'ผิดปกติ',
      _ => 'ยังไม่บันทึกวันนี้',
    };
    final color = switch (current) {
      'ok' => AppColors.drinkAccent,
      'watch' => const Color(0xFFB45309),
      'bad' => AppColors.emergencyButton,
      _ => AppColors.muted,
    };
    return SoftSurface(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'อาการวันนี้',
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _StatusChoice(
                label: 'ปกติ',
                selected: current == 'ok',
                color: AppColors.drinkAccent,
                onTap: () => session.saveDayStatus('ok'),
              ),
              const SizedBox(width: 8),
              _StatusChoice(
                label: 'ต้องเฝ้า',
                selected: current == 'watch',
                color: const Color(0xFFB45309),
                onTap: () => session.saveDayStatus('watch'),
              ),
              const SizedBox(width: 8),
              _StatusChoice(
                label: 'ผิดปกติ',
                selected: current == 'bad',
                color: AppColors.emergencyButton,
                onTap: () => session.saveDayStatus('bad'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusChoice extends StatelessWidget {
  const _StatusChoice({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: selected ? color : AppColors.background,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CareQueue extends StatefulWidget {
  const _CareQueue();

  @override
  State<_CareQueue> createState() => _CareQueueState();
}

class _CareQueueState extends State<_CareQueue> {
  String? _patientId;
  List<CareTask> _tasks = [];
  List<MedicineTime> _times = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final patientId = AppScope.of(context).patientId;
    if (patientId == _patientId) return;
    _patientId = patientId;
    _tasks = [];
    _times = [];
    if (patientId == null) return;
    final session = SessionScope.of(context);
    session.loadCareTasks(patientId).then((tasks) {
      if (!mounted || patientId != _patientId) return;
      setState(() => _tasks = tasks);
    });
    session.loadMedicineTimes(patientId).then((times) {
      if (!mounted || patientId != _patientId) return;
      setState(() => _times = times);
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final now = DateTime.now();
    final minuteNow = now.hour * 60 + now.minute;
    final nextMeal = _nextTask(_tasks, CareTaskKind.meal, minuteNow);
    final nextMedicine = _nextTime(_times, minuteNow);
    final last = session.lastTurnedAt;
    return SoftSurface(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ตอนนี้ต้องทำอะไร',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            last == null ? 'ยังไม่เคยพลิกตัว' : 'พลิกล่าสุด ${_when(last)}',
            style: const TextStyle(fontSize: 15, color: AppColors.navy),
          ),
          if (session.dueMedicines.isEmpty &&
              session.dueCareTasks.isEmpty &&
              !session.turnDue)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 8),
              child: Text(
                _upcoming(nextMeal, nextMedicine),
                style: const TextStyle(fontSize: 15, color: AppColors.muted),
              ),
            ),
          for (final dose in session.dueMedicines)
            _QueueButton(
              label: 'ให้ยาแล้ว · ${dose.name}',
              onPressed: () => session.acknowledgeMedicine(dose),
            ),
          if (session.turnDue)
            _QueueButton(
              label: 'พลิกแล้ว',
              onPressed: () {
                final patientId = session.state.patientId;
                if (patientId != null) session.acknowledgeTurn(patientId);
              },
            ),
          for (final due in session.dueCareTasks)
            _QueueButton(
              label: '${_doneLabel(due.task.kind)} · ${due.task.title}',
              onPressed: () => session.acknowledgeCareTask(due),
            ),
        ],
      ),
    );
  }

  String _upcoming(CareTask? meal, MedicineTime? medicine) {
    final parts = <String>[
      if (medicine != null) 'ยาถัดไป ${_clock(medicine.minuteOfDay)} ${medicine.name}',
      if (meal != null) 'มื้อถัดไป ${_clock(meal.minuteOfDay)}',
    ];
    if (parts.isEmpty) return 'ไม่มีงานค้างในตอนนี้';
    return parts.join('\n');
  }
}

class _QueueButton extends StatelessWidget {
  const _QueueButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 6),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: FilledButton(
          onPressed: onPressed,
          child: Text(label),
        ),
      ),
    );
  }
}

String _todayKey() {
  final now = DateTime.now();
  final month = now.month.toString().padLeft(2, '0');
  final day = now.day.toString().padLeft(2, '0');
  return '${now.year}-$month-$day';
}

String _clock(int minute) {
  final hour = (minute ~/ 60).toString().padLeft(2, '0');
  final rest = (minute % 60).toString().padLeft(2, '0');
  return '$hour:$rest น.';
}

String _when(DateTime time) {
  final local = time.toLocal();
  final now = DateTime.now();
  final clock =
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')} น.';
  final sameDay =
      local.year == now.year && local.month == now.month && local.day == now.day;
  if (sameDay) return clock;
  return '${local.day}/${local.month} $clock';
}

String _doneLabel(CareTaskKind kind) {
  return switch (kind) {
    CareTaskKind.meal => 'ทำให้แล้ว',
    CareTaskKind.turn => 'พลิกแล้ว',
    CareTaskKind.other => 'ทำแล้ว',
  };
}

CareTask? _nextTask(List<CareTask> tasks, CareTaskKind kind, int minuteNow) {
  final matches = [for (final task in tasks) if (task.kind == kind) task]
    ..sort((a, b) => a.minuteOfDay.compareTo(b.minuteOfDay));
  for (final task in matches) {
    if (task.minuteOfDay > minuteNow) return task;
  }
  return matches.isEmpty ? null : matches.first;
}

MedicineTime? _nextTime(List<MedicineTime> times, int minuteNow) {
  final sorted = [...times]..sort((a, b) => a.minuteOfDay.compareTo(b.minuteOfDay));
  for (final time in sorted) {
    if (time.minuteOfDay > minuteNow) return time;
  }
  return sorted.isEmpty ? null : sorted.first;
}

class _HomeActionCard extends StatelessWidget {
  const _HomeActionCard({
    required this.color,
    required this.foreground,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Color color;
  final Color foreground;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitleColor = foreground == Colors.white
        ? Colors.white.withValues(alpha: 0.86)
        : AppColors.muted;
    return SoftSurface(
      onTap: onTap,
      color: color,
      radius: 28,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 30),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: foreground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 13, color: subtitleColor),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: foreground),
        ],
      ),
    );
  }
}
