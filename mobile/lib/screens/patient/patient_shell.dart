import 'package:bed_care/screens/patient/health_screen.dart';
import 'package:bed_care/screens/patient/home_screen.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:bed_care/widgets/care_reminders.dart';
import 'package:bed_care/widgets/care_reply_host.dart';
import 'package:bed_care/widgets/patient_bottom_nav.dart';
import 'package:flutter/material.dart';

class PatientShell extends StatefulWidget {
  const PatientShell({super.key});

  @override
  State<PatientShell> createState() => _PatientShellState();
}

class _PatientShellState extends State<PatientShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _index,
        children: [
          const HomeScreen(),
          const HealthScreen(),
        ],
      ),
      bottomNavigationBar: PatientBottomNav(
        index: _index,
        compact: true,
        onChanged: (index) => setState(() => _index = index),
      ),
        ),
        const MedicineAlertHost(),
        const CareReplyHost(),
      ],
    );
  }
}
