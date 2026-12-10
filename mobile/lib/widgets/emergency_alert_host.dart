import 'dart:async';

import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:flutter/material.dart';

class EmergencyAlertHost extends StatefulWidget {
  const EmergencyAlertHost({super.key});

  @override
  State<EmergencyAlertHost> createState() => _EmergencyAlertHostState();
}

class _EmergencyAlertHostState extends State<EmergencyAlertHost> {
  SessionController? _session;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = SessionScope.of(context);
    if (!identical(session, _session)) {
      _session?.removeListener(_onAlerts);
      _session = session;
      session.addListener(_onAlerts);
      WidgetsBinding.instance.addPostFrameCallback((_) => _onAlerts());
    }
  }

  @override
  void dispose() {
    _session?.removeListener(_onAlerts);
    super.dispose();
  }

  void _onAlerts() {
    if (!mounted || _busy) return;
    final session = _session;
    if (session == null || session.openAlerts.isEmpty) return;
    _busy = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_present());
    });
  }

  Future<void> _present() async {
    final session = _session;
    if (!mounted || session == null || session.openAlerts.isEmpty) {
      _busy = false;
      return;
    }
    final alert = session.openAlerts.first;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _EmergencyDialog(
          alert: alert,
          onAcknowledge: () async {
            await session.acknowledgeEmergency(alert.id);
            if (dialogContext.mounted) Navigator.of(dialogContext).pop();
          },
        );
      },
    );
    _busy = false;
    if (mounted) _onAlerts();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _EmergencyDialog extends StatefulWidget {
  const _EmergencyDialog({required this.alert, required this.onAcknowledge});

  final EmergencyAlert alert;
  final Future<void> Function() onAcknowledge;

  @override
  State<_EmergencyDialog> createState() => _EmergencyDialogState();
}

class _EmergencyDialogState extends State<_EmergencyDialog> {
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
          _error = 'รับทราบไม่สำเร็จ';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final alert = widget.alert;
    final name = alert.patientName.isEmpty ? 'คนไข้' : alert.patientName;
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
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFE4E4),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.notifications_rounded,
                  color: AppColors.emergencyButton,
                  size: 36,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'เหตุฉุกเฉิน',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.emergencyButton,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                alert.bedCode.isEmpty
                    ? 'ขอความช่วยเหลือ'
                    : 'ขอความช่วยเหลือ · ${alert.bedCode}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, color: AppColors.muted),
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
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.emergencyButton,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  onPressed: _busy ? null : _acknowledge,
                  child: Text(
                    _busy ? 'กำลังบันทึก' : 'รับทราบ',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
