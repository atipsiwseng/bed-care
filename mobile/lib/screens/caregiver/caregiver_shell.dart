import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/screens/caregiver/create_patient_screen.dart';
import 'package:bed_care/screens/caregiver/health_editor.dart';
import 'package:bed_care/screens/patient/history_screen.dart';
import 'package:bed_care/screens/patient/home_screen.dart';
import 'package:bed_care/state/app_scope.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:bed_care/widgets/care_reminders.dart';
import 'package:bed_care/widgets/emergency_alert_host.dart';
import 'package:bed_care/widgets/food_order_host.dart';
import 'package:bed_care/widgets/patient_bottom_nav.dart';
import 'package:bed_care/widgets/soft_surface.dart';
import 'package:flutter/material.dart';

class CaregiverShell extends StatefulWidget {
  const CaregiverShell({super.key});

  @override
  State<CaregiverShell> createState() => _CaregiverShellState();
}

class _CaregiverShellState extends State<CaregiverShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Stack(
      children: [
        Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _index,
        children: [
          state.patientId == null
              ? const _NeedPatient()
              : HomeScreen(
                  key: ValueKey('home-${state.patientId}'),
                  caregiver: true,
                ),
          HistoryScreen(key: ValueKey('history-${state.patientId ?? 'none'}')),
          state.patientId == null
              ? const _NeedPatient()
              : CaregiverHealth(key: ValueKey(state.patientId)),
          const _CaregiverAccount(),
        ],
      ),
      bottomNavigationBar: PatientBottomNav(
        index: _index,
        onChanged: (index) => setState(() => _index = index),
      ),
        ),
        const EmergencyAlertHost(),
        const FoodOrderHost(),
        const RoutineBannerHost(),
      ],
    );
  }
}

class _NeedPatient extends StatelessWidget {
  const _NeedPatient();

  @override
  Widget build(BuildContext context) {
    return const SafeArea(
      child: Center(
        child: Text(
          'เลือกคนไข้จากหน้าบัญชีก่อน',
          style: TextStyle(fontSize: 16, color: AppColors.muted),
        ),
      ),
    );
  }
}

class _CaregiverAccount extends StatelessWidget {
  const _CaregiverAccount();

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final state = AppScope.of(context);
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          const Text(
            'บัญชี',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            session.accountName,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 2),
          Text(session.email, style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 22),
          const Text(
            'เลือกคนไข้',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'ประวัติ เตียง และข้อมูลสุขภาพจะเป็นของคนที่เลือกเท่านั้น',
            style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          if (session.patients.isEmpty)
            const SoftSurface(
              radius: 22,
              padding: EdgeInsets.all(18),
              child: Text(
                'ยังไม่มีคนไข้ สร้างบัญชีคนไข้แล้วผูกเตียงตั้งแต่เริ่ม',
                style: TextStyle(fontSize: 14, height: 1.45, color: AppColors.muted),
              ),
            ),
          for (final patient in session.patients) ...[
            SoftSurface(
              onTap: () => session.selectPatient(patient),
              color: state.patientId == patient.id
                  ? AppColors.blueSoft
                  : Colors.white,
              radius: 22,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          patient.fullName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppColors.navy,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          patient.bedCode.isEmpty
                              ? 'ยังไม่ผูกเตียง'
                              : patient.bedCode,
                          style: const TextStyle(fontSize: 13, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    state.patientId == patient.id
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    color: state.patientId == patient.id
                        ? AppColors.blue
                        : AppColors.muted,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 6),
          if (state.patientId != null) ...[
            const _PatientPassword(),
            const SizedBox(height: 12),
          ],
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CreatePatientScreen(),
                  ),
                );
              },
              child: const Text('สร้างบัญชีคนไข้'),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 52,
            child: OutlinedButton(
              onPressed: () => session.signOut(),
              child: const Text('ออกจากระบบ'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PatientPassword extends StatefulWidget {
  const _PatientPassword();

  @override
  State<_PatientPassword> createState() => _PatientPasswordState();
}

class _PatientPasswordState extends State<_PatientPassword> {
  final _password = TextEditingController();
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final password = _password.text;
    if (password.length < 6) {
      setState(() => _error = 'รหัสอย่างน้อย 6 ตัว');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SessionScope.of(context).setPatientPassword(password);
      _password.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('บันทึกรหัสคนไข้แล้ว')),
        );
      }
    } on CareException catch (error) {
      setState(() => _error = error.message);
    } catch (_) {
      setState(() => _error = 'บันทึกรหัสไม่สำเร็จ');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = AppScope.of(context).profileName;
    return SoftSurface(
      radius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'รหัสเข้าแอปของ ${name.isEmpty ? 'คนไข้' : name}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'รหัสใหม่'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: AppColors.emergencyButton)),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'กำลังบันทึก' : 'บันทึกรหัส'),
            ),
          ),
        ],
      ),
    );
  }
}
