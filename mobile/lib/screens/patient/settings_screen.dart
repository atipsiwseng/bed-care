import 'package:bed_care/audio/button_sound.dart';
import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/state/app_scope.dart';
import 'package:bed_care/state/app_state.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:bed_care/widgets/patient_page.dart';
import 'package:bed_care/widgets/soft_surface.dart';
import 'package:flutter/material.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return PatientPage(
      title: 'การตั้งค่า',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          const Text(
            'ขนาดตัวอักษร',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'เลือกขนาดที่อ่านสบาย ใช้เฉพาะหน้าคนไข้',
            style: TextStyle(fontSize: 14, height: 1.4, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          for (final size in DisplaySize.values) ...[
            _SizeOption(size: size, selected: state.displaySize == size),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
          const Text(
            'เสียงปุ่ม',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'ได้ยินเสียงสั้น ๆ ทุกครั้งที่กด ใช้เฉพาะหน้าคนไข้',
            style: TextStyle(fontSize: 14, height: 1.4, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          SoftSurface(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            onTap: () => _toggleSound(context, !state.buttonSound),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'เปิดเสียงเมื่อกด',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                IgnorePointer(
                  child: Switch(
                    value: state.buttonSound,
                    onChanged: (_) {},
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          for (final level in ButtonSoundLevel.values) ...[
            _SoundOption(
              level: level,
              selected: state.buttonSoundLevel == level,
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 18),
          SizedBox(
            height: 52,
            child: OutlinedButton(
              onPressed: () => SessionScope.of(context).signOut(),
              child: const Text('ออกจากระบบ'),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _toggleSound(BuildContext context, bool enabled) async {
  final level = AppScope.of(context).buttonSoundLevel;
  if (enabled) ButtonSound.play(level);
  try {
    await SessionScope.of(context).setButtonSound(enabled);
  } on CareException catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error.message)),
    );
  }
}

class _SoundOption extends StatelessWidget {
  const _SoundOption({required this.level, required this.selected});

  final ButtonSoundLevel level;
  final bool selected;

  String get _label => switch (level) {
        ButtonSoundLevel.low => 'เบา',
        ButtonSoundLevel.normal => 'ปกติ',
        ButtonSoundLevel.high => 'ดัง',
      };

  String get _detail => switch (level) {
        ButtonSoundLevel.low => 'เสียงค่อย',
        ButtonSoundLevel.normal => 'เสียงที่ใช้ประจำ',
        ButtonSoundLevel.high => 'เสียงดังชัด',
      };

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => ButtonSound.play(level),
      child: SoftSurface(
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        onTap: () => _select(context),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? AppColors.blue : AppColors.muted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _detail,
                    style: const TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _select(BuildContext context) async {
    if (selected) return;
    try {
      await SessionScope.of(context).setButtonSoundLevel(level);
    } on CareException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    }
  }
}

class _SizeOption extends StatelessWidget {
  const _SizeOption({required this.size, required this.selected});

  final DisplaySize size;
  final bool selected;

  String get _label => switch (size) {
        DisplaySize.normal => 'ปกติ',
        DisplaySize.large => 'ใหญ่',
        DisplaySize.xlarge => 'ใหญ่มาก',
      };

  String get _detail => switch (size) {
        DisplaySize.normal => 'ขนาดเดิมของแอป',
        DisplaySize.large => 'ใหญ่ขึ้นประมาณหนึ่งในสาม',
        DisplaySize.xlarge => 'ใหญ่ขึ้นครึ่งหนึ่ง',
      };

  @override
  Widget build(BuildContext context) {
    return SoftSurface(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: () => _select(context),
      child: Row(
        children: [
          Icon(
            selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
            color: selected ? AppColors.blue : AppColors.muted,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(size.textScale),
                  ),
                  child: Text(
                    _label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _detail,
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _select(BuildContext context) async {
    if (selected) return;
    try {
      await SessionScope.of(context).setDisplaySize(size);
    } on CareException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    }
  }
}
