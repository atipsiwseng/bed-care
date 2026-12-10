import 'package:bed_care/content/food_catalog.dart';
import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/state/app_scope.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:bed_care/widgets/patient_page.dart';
import 'package:bed_care/widgets/soft_surface.dart';
import 'package:flutter/material.dart';

class FoodScreen extends StatefulWidget {
  const FoodScreen({super.key});

  @override
  State<FoodScreen> createState() => _FoodScreenState();
}

class _FoodScreenState extends State<FoodScreen> {
  List<MenuItem> _menu = [];
  final Set<String> _picked = {};
  var _started = false;
  var _loading = true;
  var _busy = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final patientId = AppScope.of(context).patientId;
    if (patientId == null) {
      setState(() => _loading = false);
      return;
    }
    SessionScope.of(context).loadMenu(patientId).then((menu) {
      if (!mounted) return;
      setState(() {
        _menu = menu.isEmpty
            ? [
                for (final item in standardMenu)
                  MenuItem(name: item.name, category: item.category),
              ]
            : menu;
        _loading = false;
      });
    }).catchError((_) {
      if (mounted) setState(() => _loading = false);
    });
  }

  List<String> get _order => [
        for (final group in foodGroups)
          for (final item in _menu)
            if (item.category == group.id && _picked.contains(item.name)) item.name,
      ];

  List<String> _names(String category) {
    return [
      for (final item in _menu)
        if (item.category == category) item.name,
    ];
  }

  Future<void> _send() async {
    final items = _order;
    if (items.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SessionScope.of(context).sendFoodOrder(items);
      if (!mounted) return;
      setState(() {
        _picked.clear();
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ส่งถึงผู้ดูแลแล้ว')),
      );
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
          _error = 'ส่งออเดอร์ไม่สำเร็จ';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    return PatientPage(
      title: 'อาหาร',
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                if (_menu.isEmpty)
                  const Text(
                    'ผู้ดูแลยังไม่ได้ตั้งเมนู',
                    style: TextStyle(fontSize: 16, color: AppColors.muted),
                  )
                else ...[
                  for (final group in foodGroups)
                    if (_names(group.id).isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                        decoration: BoxDecoration(
                          color: group.background,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(6, 2, 6, 10),
                              child: Row(
                                children: [
                                  Icon(group.icon, color: group.accent, size: 22),
                                  const SizedBox(width: 8),
                                  Text(
                                    group.title,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.navy,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            for (final name in _names(group.id)) ...[
                              _MenuButton(
                                name: name,
                                selected: _picked.contains(name),
                                accent: group.accent,
                                onTap: () => setState(() {
                                  if (_picked.contains(name)) {
                                    _picked.remove(name);
                                  } else {
                                    _picked.add(name);
                                  }
                                }),
                              ),
                              const SizedBox(height: 8),
                            ],
                          ],
                        ),
                      ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(color: AppColors.emergencyButton),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 64,
                    child: FilledButton(
                      onPressed: order.isEmpty || _busy ? null : _send,
                      child: Text(
                        _busy
                            ? 'กำลังส่ง'
                            : order.isEmpty
                            ? 'เลือกอาหารก่อน'
                            : 'สั่ง ${order.join(' · ')}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.name,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String name;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SoftSurface(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      onTap: onTap,
      child: Row(
        children: [
          Icon(
            selected
                ? Icons.check_circle_rounded
                : Icons.circle_outlined,
            color: selected ? accent : AppColors.muted,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
