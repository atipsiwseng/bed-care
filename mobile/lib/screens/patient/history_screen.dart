import 'package:bed_care/state/app_scope.dart';
import 'package:bed_care/state/app_state.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:bed_care/widgets/patient_page.dart';
import 'package:flutter/material.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  HistoryFilter _filter = HistoryFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SessionScope.of(context).refreshHistory();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final entries = [
      for (final entry in state.historyFor(_filter))
        if (entry.kind != HistoryKind.bed) entry,
    ];
    final watching = state.caregiverMode && state.profileName.isNotEmpty;
    final title = watching ? 'ประวัติของ ${state.profileName}' : 'ประวัติการใช้งาน';
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TabTitle(title: title),
          if (watching)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                state.bedCode.isEmpty
                    ? 'เฉพาะคนไข้คนนี้'
                    : 'เฉพาะ ${state.bedCode} ไม่รวมคนไข้คนอื่น',
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                _FilterChip(
                  label: 'ทั้งหมด',
                  selected: _filter == HistoryFilter.all,
                  onTap: () => setState(() => _filter = HistoryFilter.all),
                ),
                _FilterChip(
                  label: 'อาหาร',
                  selected: _filter == HistoryFilter.food,
                  onTap: () => setState(() => _filter = HistoryFilter.food),
                ),
                _FilterChip(
                  label: 'ฉุกเฉิน',
                  selected: _filter == HistoryFilter.emergency,
                  onTap: () => setState(() => _filter = HistoryFilter.emergency),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: entries.isEmpty
                ? Center(
                    child: Text(
                      state.caregiverMode && state.patientId == null
                          ? 'เลือกคนไข้จากหน้าบัญชีก่อน'
                          : watching
                          ? 'ยังไม่มีประวัติของ ${state.profileName}'
                          : 'ยังไม่มีประวัติ',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 15, color: AppColors.muted),
                    ),
                  )
                : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              itemCount: entries.length,
              separatorBuilder: (context, index) => const SizedBox(height: 18),
              itemBuilder: (context, index) {
                return _HistoryRow(entry: entries[index]);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? AppColors.blue : Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : AppColors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry});

  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final (icon, background, foreground) = switch (entry.kind) {
      HistoryKind.bed => (
        Icons.bed_rounded,
        AppColors.blueSoft,
        AppColors.blue,
      ),
      HistoryKind.food => (
        Icons.restaurant_rounded,
        AppColors.food,
        AppColors.foodAccent,
      ),
      HistoryKind.drink => (
        Icons.local_cafe_rounded,
        AppColors.drink,
        AppColors.drinkAccent,
      ),
      HistoryKind.emergency => (
        Icons.notifications_rounded,
        const Color(0xFFFFE4E4),
        AppColors.emergencyButton,
      ),
      HistoryKind.medicine => (
        Icons.medication_rounded,
        AppColors.blueSoft,
        AppColors.blue,
      ),
      HistoryKind.turn => (
        Icons.rotate_right_rounded,
        AppColors.food,
        AppColors.foodAccent,
      ),
      HistoryKind.care => (
        Icons.event_note_rounded,
        AppColors.blueSoft,
        AppColors.blue,
      ),
    };

    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: background, shape: BoxShape.circle),
          child: Icon(icon, color: foreground, size: 24),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                entry.timeLabel,
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              if (entry.status != null) ...[
                const SizedBox(height: 2),
                Text(
                  entry.status!,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: entry.status!.startsWith('ผู้ดูแล')
                        ? FontWeight.w700
                        : FontWeight.w600,
                    color: entry.status!.startsWith('ผู้ดูแล')
                        ? AppColors.navy
                        : AppColors.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

