import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/state/app_scope.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:bed_care/widgets/patient_page.dart';
import 'package:bed_care/widgets/soft_surface.dart';
import 'package:flutter/material.dart';

class CareScheduleScreen extends StatefulWidget {
  const CareScheduleScreen({super.key});

  @override
  State<CareScheduleScreen> createState() => _CareScheduleScreenState();
}

class _CareScheduleScreenState extends State<CareScheduleScreen> {
  final List<CareTask> _tasks = [];
  final TextEditingController _label = TextEditingController();
  CareTaskKind _kind = CareTaskKind.meal;
  bool _started = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final patientId = AppScope.of(context).patientId;
    if (patientId == null) {
      setState(() {
        _loading = false;
        _error = 'ยังไม่ได้เลือกคนไข้';
      });
      return;
    }
    SessionScope.of(context).loadCareTasks(patientId).then((tasks) {
      if (!mounted) return;
      setState(() {
        _tasks
          ..clear()
          ..addAll(tasks)
          ..sort((a, b) => a.minuteOfDay.compareTo(b.minuteOfDay));
        _loading = false;
      });
    }).catchError((Object _) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'โหลดตารางไม่สำเร็จ';
      });
    });
  }

  Future<void> _addTime() async {
    final label = _label.text.trim();
    if (_kind == CareTaskKind.other && label.isEmpty) {
      setState(() => _error = 'กรุณาใส่ชื่องาน');
      return;
    }
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null) return;
    final minute = picked.hour * 60 + picked.minute;
    final task = CareTask(
      kind: _kind,
      minuteOfDay: minute,
      label: _kind == CareTaskKind.other ? label : '',
    );
    final duplicate = _tasks.any(
      (item) =>
          item.kind == task.kind &&
          item.minuteOfDay == task.minuteOfDay &&
          item.title == task.title,
    );
    setState(() {
      _error = null;
      if (!duplicate) _tasks.add(task);
      _tasks.sort((a, b) => a.minuteOfDay.compareTo(b.minuteOfDay));
      if (_kind == CareTaskKind.other) _label.clear();
    });
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SessionScope.of(context).saveCareTasks(_tasks);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('บันทึกตารางดูแลแล้ว')),
      );
    } on CareException catch (error) {
      setState(() => _error = error.message);
    } catch (_) {
      setState(() => _error = 'บันทึกตารางไม่สำเร็จ');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PatientPage(
      title: 'ตารางดูแล',
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    children: [
                      const Text(
                        'เตือนผู้ดูแลทุกวัน ถ้าใส่เวลาพลิกตัว จะใช้เวลานี้แทนทุก 2 ชั่วโมง',
                        style: TextStyle(fontSize: 14, color: AppColors.muted),
                      ),
                      const SizedBox(height: 14),
                      if (_tasks.isEmpty)
                        const SoftSurface(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 18,
                          ),
                          child: Text(
                            'ยังไม่มีรายการ ถ้าไม่ใส่เวลาพลิกตัว ระบบเตือนทุก 2 ชั่วโมง',
                            style: TextStyle(fontSize: 16, color: AppColors.muted),
                          ),
                        )
                      else
                        for (final task in [..._tasks]
                          ..sort((a, b) => a.minuteOfDay.compareTo(b.minuteOfDay)))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: SoftSurface(
                              padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                              child: Row(
                                children: [
                                  Text(
                                    _clock(task.minuteOfDay),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.blue,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      task.title,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.navy,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'ลบรายการ',
                                    onPressed: _busy
                                        ? null
                                        : () => setState(() => _tasks.remove(task)),
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final kind in CareTaskKind.values)
                            ChoiceChip(
                              label: Text(_kindLabel(kind)),
                              selected: _kind == kind,
                              onSelected: _busy
                                  ? null
                                  : (_) => setState(() => _kind = kind),
                            ),
                        ],
                      ),
                      if (_kind == CareTaskKind.other) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final preset in const ['เช็ดตัว', 'ป้อนน้ำ', 'ห้องน้ำ'])
                              ActionChip(
                                label: Text(preset),
                                onPressed: _busy
                                    ? null
                                    : () => setState(() => _label.text = preset),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _label,
                          decoration: _field('ชื่องาน เช่น อาบน้ำ'),
                        ),
                      ],
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _addTime,
                          icon: const Icon(Icons.schedule_rounded),
                          label: const Text('เพิ่มเวลา'),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: const TextStyle(color: AppColors.emergencyButton),
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: _busy ? null : _save,
                      child: Text(_busy ? 'กำลังบันทึก' : 'บันทึกตาราง'),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

String _kindLabel(CareTaskKind kind) {
  return switch (kind) {
    CareTaskKind.meal => 'กินข้าว',
    CareTaskKind.turn => 'พลิกตัว',
    CareTaskKind.other => 'อื่น ๆ',
  };
}

String _clock(int minute) {
  final hour = (minute ~/ 60).toString().padLeft(2, '0');
  final rest = (minute % 60).toString().padLeft(2, '0');
  return '$hour:$rest น.';
}

InputDecoration _field(String label) {
  return InputDecoration(
    labelText: label,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: AppColors.line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: AppColors.line),
    ),
  );
}
