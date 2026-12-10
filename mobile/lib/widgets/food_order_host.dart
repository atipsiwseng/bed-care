import 'dart:async';

import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:flutter/material.dart';

class FoodOrderHost extends StatefulWidget {
  const FoodOrderHost({super.key});

  @override
  State<FoodOrderHost> createState() => _FoodOrderHostState();
}

class _FoodOrderHostState extends State<FoodOrderHost> {
  SessionController? _session;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = SessionScope.of(context);
    if (!identical(session, _session)) {
      _session?.removeListener(_onOrders);
      _session = session;
      session.addListener(_onOrders);
      WidgetsBinding.instance.addPostFrameCallback((_) => _onOrders());
    }
  }

  @override
  void dispose() {
    _session?.removeListener(_onOrders);
    super.dispose();
  }

  void _onOrders() {
    if (!mounted || _busy) return;
    final session = _session;
    if (session == null || session.openAlerts.isNotEmpty) return;
    if (session.openFoodOrders.isEmpty) return;
    _busy = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_present());
    });
  }

  Future<void> _present() async {
    final session = _session;
    if (!mounted ||
        session == null ||
        session.openAlerts.isNotEmpty ||
        session.openFoodOrders.isEmpty) {
      _busy = false;
      return;
    }
    final order = session.openFoodOrders.first;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _FoodOrderDialog(
          order: order,
          onAcknowledge: () async {
            await session.acknowledgeFoodOrder(order.id);
            if (dialogContext.mounted) Navigator.of(dialogContext).pop();
          },
        );
      },
    );
    _busy = false;
    if (mounted) _onOrders();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _FoodOrderDialog extends StatefulWidget {
  const _FoodOrderDialog({required this.order, required this.onAcknowledge});

  final FoodOrder order;
  final Future<void> Function() onAcknowledge;

  @override
  State<_FoodOrderDialog> createState() => _FoodOrderDialogState();
}

class _FoodOrderDialogState extends State<_FoodOrderDialog> {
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
          _error = 'รับออเดอร์ไม่สำเร็จ';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final bed = order.bedCode.isEmpty ? '' : 'เตียง ${order.bedCode}';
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
              const Text(
                'ออเดอร์อาหาร',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.foodAccent,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                order.patientName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
              if (bed.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(bed, style: const TextStyle(color: AppColors.muted)),
              ],
              const SizedBox(height: 14),
              for (final item in order.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    item,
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
                  onPressed: _busy ? null : _acknowledge,
                  child: Text(_busy ? 'กำลังบันทึก' : 'รับออเดอร์'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
