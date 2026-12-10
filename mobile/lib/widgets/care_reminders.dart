import 'dart:async';

import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:flutter/material.dart';

class MedicineAlertHost extends StatefulWidget {
  const MedicineAlertHost({super.key});

  @override
  State<MedicineAlertHost> createState() => _MedicineAlertHostState();
}

class _MedicineAlertHostState extends State<MedicineAlertHost> {
  SessionController? _session;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = SessionScope.of(context);
    if (!identical(session, _session)) {
      _session?.removeListener(_onDoses);
      _session = session;
      session.addListener(_onDoses);
      WidgetsBinding.instance.addPostFrameCallback((_) => _onDoses());
    }
  }

  @override
  void dispose() {
    _session?.removeListener(_onDoses);
    super.dispose();
  }

  void _onDoses() {
    if (!mounted || _busy) return;
    final session = _session;
    if (session == null || session.dueMedicines.isEmpty) return;
    _busy = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_present());
    });
  }

  Future<void> _present() async {
    final session = _session;
    if (!mounted || session == null || session.dueMedicines.isEmpty) {
      _busy = false;
      return;
    }
    final dose = session.dueMedicines.first;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _AckDialog(
          title: 'ถึงเวลากินยา',
          headline: dose.name,
          detail: _clock(dose.minuteOfDay),
          action: 'กินแล้ว',
          onAcknowledge: () async {
            await session.acknowledgeMedicine(dose);
            if (dialogContext.mounted) Navigator.of(dialogContext).pop();
          },
        );
      },
    );
    _busy = false;
    if (mounted) _onDoses();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class CareTaskAlertHost extends StatefulWidget {
  const CareTaskAlertHost({super.key});

  @override
  State<CareTaskAlertHost> createState() => _CareTaskAlertHostState();
}

class _CareTaskAlertHostState extends State<CareTaskAlertHost> {
  SessionController? _session;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = SessionScope.of(context);
    if (!identical(session, _session)) {
      _session?.removeListener(_onTasks);
      _session = session;
      session.addListener(_onTasks);
      WidgetsBinding.instance.addPostFrameCallback((_) => _onTasks());
    }
  }

  @override
  void dispose() {
    _session?.removeListener(_onTasks);
    super.dispose();
  }

  void _onTasks() {
    if (!mounted || _busy) return;
    final session = _session;
    if (session == null || session.dueCareTasks.isEmpty) return;
    _busy = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_present());
    });
  }

  Future<void> _present() async {
    final session = _session;
    if (!mounted || session == null || session.dueCareTasks.isEmpty) {
      _busy = false;
      return;
    }
    final due = session.dueCareTasks.first;
    final name = session.state.profileName;
    final who = name.isEmpty ? 'คนไข้' : name;
    final (title, headline, detail, action) = switch (due.task.kind) {
      CareTaskKind.meal => (
        'ถึงเวลากินข้าว',
        who,
        _clock(due.task.minuteOfDay),
        'ทำให้แล้ว',
      ),
      CareTaskKind.turn => (
        'ถึงเวลาพลิกตัว',
        who,
        'พลิกตัวเพื่อลดการกดทับ เตียงยังไม่พลิกให้เอง',
        'พลิกแล้ว',
      ),
      CareTaskKind.other => (
        'ถึงเวลางานดูแล',
        due.task.title,
        _clock(due.task.minuteOfDay),
        'ทำแล้ว',
      ),
    };
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _AckDialog(
          title: title,
          headline: headline,
          detail: detail,
          action: action,
          onAcknowledge: () async {
            await session.acknowledgeCareTask(due);
            if (dialogContext.mounted) Navigator.of(dialogContext).pop();
          },
        );
      },
    );
    _busy = false;
    if (mounted) _onTasks();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class TurnAlertHost extends StatefulWidget {
  const TurnAlertHost({super.key});

  @override
  State<TurnAlertHost> createState() => _TurnAlertHostState();
}

class _TurnAlertHostState extends State<TurnAlertHost> {
  SessionController? _session;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = SessionScope.of(context);
    if (!identical(session, _session)) {
      _session?.removeListener(_onTurn);
      _session = session;
      session.addListener(_onTurn);
      WidgetsBinding.instance.addPostFrameCallback((_) => _onTurn());
    }
  }

  @override
  void dispose() {
    _session?.removeListener(_onTurn);
    super.dispose();
  }

  void _onTurn() {
    if (!mounted || _busy) return;
    final session = _session;
    if (session == null || !session.turnDue) return;
    final patientId = session.state.patientId;
    if (patientId == null) return;
    final name = session.state.profileName;
    _busy = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_present(patientId, name));
    });
  }

  Future<void> _present(String patientId, String name) async {
    final session = _session;
    if (!mounted || session == null || !session.turnDue) {
      _busy = false;
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _AckDialog(
          title: 'ถึงเวลาพลิกตัว',
          headline: name.isEmpty ? 'คนไข้' : name,
          detail: 'พลิกตัวเพื่อลดการกดทับ เตียงยังไม่พลิกให้เอง',
          action: 'พลิกแล้ว',
          onAcknowledge: () async {
            await session.acknowledgeTurn(patientId);
            if (dialogContext.mounted) Navigator.of(dialogContext).pop();
          },
        );
      },
    );
    _busy = false;
    if (mounted) _onTurn();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _AckDialog extends StatefulWidget {
  const _AckDialog({
    required this.title,
    required this.headline,
    required this.detail,
    required this.action,
    required this.onAcknowledge,
  });

  final String title;
  final String headline;
  final String detail;
  final String action;
  final Future<void> Function() onAcknowledge;

  @override
  State<_AckDialog> createState() => _AckDialogState();
}

class _AckDialogState extends State<_AckDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _acknowledge() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onAcknowledge();
    } on CareException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'บันทึกไม่สำเร็จ';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.blue,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.headline,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.detail,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: AppColors.muted,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.emergencyButton),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _busy ? null : _acknowledge,
                  child: Text(_busy ? 'กำลังบันทึก' : widget.action),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _clock(int minute) {
  final hour = (minute ~/ 60).toString().padLeft(2, '0');
  final rest = (minute % 60).toString().padLeft(2, '0');
  return '$hour:$rest น.';
}

class RoutineBannerHost extends StatefulWidget {
  const RoutineBannerHost({super.key});

  @override
  State<RoutineBannerHost> createState() => _RoutineBannerHostState();
}

class _RoutineBannerHostState extends State<RoutineBannerHost> {
  final Map<String, DateTime> _snoozed = {};
  var _busy = false;

  bool _awake(String key) {
    final until = _snoozed[key];
    return until == null || !until.isAfter(DateTime.now());
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('บันทึกไม่สำเร็จ')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final banner = _pick(session);
    if (banner == null) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
        child: Material(
          color: Colors.white,
          elevation: 8,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  banner.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  banner.detail,
                  style: const TextStyle(fontSize: 14, color: AppColors.muted),
                ),
                Row(
                  children: [
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _snoozed[banner.key] = DateTime.now().add(
                                const Duration(minutes: 10),
                              );
                            }),
                      child: const Text('ไว้ทีหลัง'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: _busy ? null : () => _run(banner.action),
                      child: Text(_busy ? 'กำลังบันทึก' : banner.label),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  _BannerItem? _pick(SessionController session) {
    for (final dose in session.dueMedicines) {
      final key = 'med-${dose.scheduleId}';
      if (_awake(key)) {
        return _BannerItem(
          key: key,
          title: 'ถึงเวลากินยา',
          detail: '${dose.name} · ${_clock(dose.minuteOfDay)}',
          label: 'ให้ยาแล้ว',
          action: () => session.acknowledgeMedicine(dose),
        );
      }
    }
    if (session.turnDue && _awake('turn')) {
      final patientId = session.state.patientId;
      if (patientId != null) {
        final name = session.state.profileName;
        return _BannerItem(
          key: 'turn',
          title: 'ถึงเวลาพลิกตัว',
          detail: name.isEmpty ? 'คนไข้' : name,
          label: 'พลิกแล้ว',
          action: () => session.acknowledgeTurn(patientId),
        );
      }
    }
    for (final due in session.dueCareTasks) {
      final id = due.task.id;
      if (id == null || !_awake('care-$id')) continue;
      final (title, label) = switch (due.task.kind) {
        CareTaskKind.meal => ('ถึงเวลากินข้าว', 'ทำให้แล้ว'),
        CareTaskKind.turn => ('ถึงเวลาพลิกตัว', 'พลิกแล้ว'),
        CareTaskKind.other => ('ถึงเวลางานดูแล', 'ทำแล้ว'),
      };
      return _BannerItem(
        key: 'care-$id',
        title: title,
        detail: '${due.task.title} · ${_clock(due.task.minuteOfDay)}',
        label: label,
        action: () => session.acknowledgeCareTask(due),
      );
    }
    return null;
  }
}

class _BannerItem {
  const _BannerItem({
    required this.key,
    required this.title,
    required this.detail,
    required this.label,
    required this.action,
  });

  final String key;
  final String title;
  final String detail;
  final String label;
  final Future<void> Function() action;
}
