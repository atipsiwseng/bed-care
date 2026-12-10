import 'dart:async';

import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:flutter/material.dart';

class CareReplyHost extends StatefulWidget {
  const CareReplyHost({super.key});

  @override
  State<CareReplyHost> createState() => _CareReplyHostState();
}

class _CareReplyHostState extends State<CareReplyHost> {
  SessionController? _session;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = SessionScope.of(context);
    if (!identical(session, _session)) {
      _session?.removeListener(_onReplies);
      _session = session;
      session.addListener(_onReplies);
      WidgetsBinding.instance.addPostFrameCallback((_) => _onReplies());
    }
  }

  @override
  void dispose() {
    _session?.removeListener(_onReplies);
    super.dispose();
  }

  void _onReplies() {
    if (!mounted || _busy) return;
    final session = _session;
    if (session == null || session.state.caregiverMode) return;
    if (session.dueMedicines.isNotEmpty || session.careReplies.isEmpty) return;
    _busy = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_present());
    });
  }

  Future<void> _present() async {
    final session = _session;
    if (!mounted ||
        session == null ||
        session.dueMedicines.isNotEmpty ||
        session.careReplies.isEmpty) {
      _busy = false;
      return;
    }
    final reply = session.careReplies.first;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _CareReplyDialog(
          reply: reply,
          onSeen: () async {
            await session.markCareReplySeen(reply.id);
            if (dialogContext.mounted) Navigator.of(dialogContext).pop();
          },
        );
      },
    );
    _busy = false;
    if (mounted) _onReplies();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _CareReplyDialog extends StatefulWidget {
  const _CareReplyDialog({required this.reply, required this.onSeen});

  final CareReply reply;
  final Future<void> Function() onSeen;

  @override
  State<_CareReplyDialog> createState() => _CareReplyDialogState();
}

class _CareReplyDialogState extends State<_CareReplyDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _seen() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSeen();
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
    final reply = widget.reply;
    final emergency = reply.emergency;
    final lines = emergency
        ? [reply.title.isEmpty ? 'ขอความช่วยเหลือ' : reply.title]
        : reply.items;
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
                decoration: BoxDecoration(
                  color: emergency ? const Color(0xFFFFE4E4) : AppColors.food,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  emergency
                      ? Icons.notifications_rounded
                      : Icons.restaurant_rounded,
                  color: emergency
                      ? AppColors.emergencyButton
                      : AppColors.foodAccent,
                  size: 36,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                emergency ? 'ผู้ดูแลรับทราบแล้ว' : 'ผู้ดูแลรับออเดอร์แล้ว',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 12),
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    line,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppColors.navy,
                    ),
                  ),
                ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.emergencyButton),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _busy ? null : _seen,
                  child: Text(
                    _busy ? 'กำลังบันทึก' : 'เข้าใจแล้ว',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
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
