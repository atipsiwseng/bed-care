import 'package:bed_care/theme/app_colors.dart';
import 'package:flutter/material.dart';

class PatientBottomNav extends StatelessWidget {
  const PatientBottomNav({
    super.key,
    required this.index,
    required this.onChanged,
    this.compact = false,
  });

  final int index;
  final ValueChanged<int> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: compact ? 76 : 64,
            child: Row(
              children: [
                _item(0, Icons.home_rounded, Icons.home_outlined, 'หน้าหลัก'),
                if (!compact)
                  _item(1, Icons.article_rounded, Icons.article_outlined, 'ประวัติ'),
                _item(
                  compact ? 1 : 2,
                  Icons.favorite_rounded,
                  Icons.favorite_border_rounded,
                  'ข้อมูลสุขภาพ',
                ),
                if (!compact)
                  _item(
                    3,
                    Icons.person_rounded,
                    Icons.person_outline_rounded,
                    'บัญชี',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(
    int itemIndex,
    IconData selectedIcon,
    IconData icon,
    String label,
  ) {
    final selected = index == itemIndex;
    final color = selected ? AppColors.blue : AppColors.muted;
    return Expanded(
      child: InkWell(
        onTap: () => onChanged(itemIndex),
        enableFeedback: false,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              decoration: BoxDecoration(
                color: selected ? AppColors.blueSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(selected ? selectedIcon : icon, color: color, size: 24),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: color,
                    fontSize: compact ? 16 : 12,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
