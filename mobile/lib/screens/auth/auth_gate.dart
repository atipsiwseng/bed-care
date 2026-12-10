import 'package:bed_care/screens/auth/caregiver_auth_screen.dart';
import 'package:bed_care/screens/auth/patient_auth_screen.dart';
import 'package:bed_care/screens/caregiver/caregiver_shell.dart';
import 'package:bed_care/screens/patient/patient_shell.dart';
import 'package:bed_care/state/app_scope.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:bed_care/widgets/soft_surface.dart';
import 'package:flutter/material.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final state = AppScope.of(context);
    if (session.phase == SessionPhase.loading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.blue)),
      );
    }
    if (session.phase == SessionPhase.signedOut) return const RoleScreen();
    if (session.error != null && state.patientId == null && patientsEmpty(session)) {
      return _LoadProblem(message: session.error!);
    }
    if (state.caregiverMode) return const CaregiverShell();
    return const PatientShell();
  }

  bool patientsEmpty(SessionController session) => session.patients.isEmpty;
}

class _LoadProblem extends StatelessWidget {
  const _LoadProblem({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, color: AppColors.navy),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => SessionScope.of(context).signOut(),
                child: const Text('ออกจากระบบ'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RoleScreen extends StatelessWidget {
  const RoleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
          children: [
            const Text(
              'เตียงดูแล',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'เลือกวิธีเข้าสู่ระบบ',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: AppColors.muted),
            ),
            const SizedBox(height: 28),
            _RoleCard(
              title: 'ผู้ดูแล',
              subtitle: 'เข้าสู่ระบบหรือสร้างบัญชีใหม่',
              icon: Icons.health_and_safety_rounded,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CaregiverAuthScreen(),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            _RoleCard(
              title: 'ผู้ป่วย',
              subtitle: 'เข้าสู่ระบบด้วยชื่อและรหัสที่ผู้ดูแลสร้างให้',
              icon: Icons.person_rounded,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PatientAuthScreen(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SoftSurface(
      onTap: onTap,
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: AppColors.blueSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.blue),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ],
      ),
    );
  }
}
