import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:bed_care/widgets/patient_page.dart';
import 'package:flutter/material.dart';

class CaregiverAuthScreen extends StatefulWidget {
  const CaregiverAuthScreen({super.key});

  @override
  State<CaregiverAuthScreen> createState() => _CaregiverAuthScreenState();
}

class _CaregiverAuthScreenState extends State<CaregiverAuthScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _creating = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final session = SessionScope.of(context);
    try {
      if (_creating) {
        await session.createCaregiver(
          fullName: _name.text,
          email: _email.text,
          password: _password.text,
        );
      } else {
        await session.signInCaregiver(
          email: _email.text,
          password: _password.text,
        );
      }
      if (!mounted) return;
      await session.whenReady();
      if (!mounted) return;
      final navigator = Navigator.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!navigator.mounted) return;
        navigator.popUntil((route) => route.isFirst);
      });
      return;
    } on CareException catch (error) {
      setState(() => _error = error.message);
    } catch (_) {
      setState(() => _error = 'เข้าสู่ระบบไม่สำเร็จ');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PatientPage(
      title: 'ผู้ดูแล',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('เข้าสู่ระบบ')),
              ButtonSegment(value: true, label: Text('สร้างบัญชี')),
            ],
            selected: {_creating},
            onSelectionChanged: (value) => setState(() {
              _creating = value.first;
              _error = null;
            }),
          ),
          const SizedBox(height: 18),
          if (_creating) ...[
            _Field(controller: _name, label: 'ชื่อ'),
            const SizedBox(height: 12),
          ],
          _Field(controller: _email, label: 'อีเมล', keyboard: TextInputType.emailAddress),
          const SizedBox(height: 12),
          _Field(controller: _password, label: 'รหัสผ่าน', secret: true),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: AppColors.emergencyButton)),
          ],
          const SizedBox(height: 18),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'กำลังทำรายการ' : _creating ? 'สร้างบัญชี' : 'เข้าสู่ระบบ'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    this.secret = false,
    this.keyboard,
  });

  final TextEditingController controller;
  final String label;
  final bool secret;
  final TextInputType? keyboard;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: secret,
      keyboardType: keyboard,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
