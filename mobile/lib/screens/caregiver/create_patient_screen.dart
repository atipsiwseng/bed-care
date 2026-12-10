import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:bed_care/widgets/bed_code_field.dart';
import 'package:bed_care/widgets/patient_page.dart';
import 'package:flutter/material.dart';

class CreatePatientScreen extends StatefulWidget {
  const CreatePatientScreen({super.key});

  @override
  State<CreatePatientScreen> createState() => _CreatePatientScreenState();
}

class _CreatePatientScreenState extends State<CreatePatientScreen> {
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _bed = TextEditingController(text: 'BED-001');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    _bed.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SessionScope.of(context).createPatient(
        fullName: _name.text,
        password: _password.text,
        bedCode: _bed.text,
      );
      if (mounted) Navigator.of(context).pop();
    } on CareException catch (error) {
      setState(() => _error = error.message);
    } catch (_) {
      setState(() => _error = 'สร้างคนไข้ไม่สำเร็จ');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PatientPage(
      title: 'สร้างคนไข้',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          const Text(
            'ใส่ชื่อ รหัสผ่าน และเตียง คนไข้ใช้ชื่อกับรหัสนี้เข้าสู่ระบบ',
            style: TextStyle(fontSize: 14, height: 1.45, color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          TextField(controller: _name, decoration: _box('ชื่อ')),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: _box('รหัสผ่าน'),
          ),
          const SizedBox(height: 12),
          BedCodeField(controller: _bed),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: AppColors.emergencyButton)),
          ],
          const SizedBox(height: 18),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'กำลังสร้าง' : 'สร้างและผูกเตียง'),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _box(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    );
  }
}
