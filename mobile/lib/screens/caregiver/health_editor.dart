import 'package:bed_care/content/food_catalog.dart';
import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/screens/patient/health_screen.dart';
import 'package:bed_care/state/app_scope.dart';
import 'package:bed_care/state/session_controller.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:bed_care/widgets/bed_code_field.dart';
import 'package:bed_care/widgets/soft_surface.dart';
import 'package:flutter/material.dart';

class CaregiverHealth extends StatefulWidget {
  const CaregiverHealth({super.key});

  @override
  State<CaregiverHealth> createState() => _CaregiverHealthState();
}

class _CaregiverHealthState extends State<CaregiverHealth> {
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    if (!_editing) {
      return HealthScreen(onEdit: () => setState(() => _editing = true));
    }
    final state = AppScope.of(context);
    return HealthEditor(
      name: state.profileName,
      age: state.profileAge,
      bedStatus: state.bedStatus,
      bedCode: state.bedCode,
      notes: state.medicalNotes,
      conditions: state.conditions,
      medications: state.medications,
      onCancel: () => setState(() => _editing = false),
      onSaved: () => setState(() => _editing = false),
    );
  }
}

class HealthEditor extends StatefulWidget {
  const HealthEditor({
    super.key,
    required this.name,
    required this.age,
    required this.bedStatus,
    required this.bedCode,
    required this.notes,
    required this.conditions,
    required this.medications,
    this.onCancel,
    this.onSaved,
  });

  final String name;
  final int? age;
  final String bedStatus;
  final String bedCode;
  final String notes;
  final List<String> conditions;
  final List<String> medications;
  final VoidCallback? onCancel;
  final VoidCallback? onSaved;

  @override
  State<HealthEditor> createState() => _HealthEditorState();
}

class _HealthEditorState extends State<HealthEditor> {
  late final TextEditingController _name;
  late final TextEditingController _age;
  late final TextEditingController _status;
  late final TextEditingController _bed;
  late final TextEditingController _notes;
  late final TextEditingController _conditionItem;
  late final TextEditingController _medicineItem;
  late final TextEditingController _foodItem;
  late final TextEditingController _drinkItem;
  late final TextEditingController _specialItem;
  late List<String> _conditions;
  late List<String> _medications;
  List<String> _food = [];
  List<String> _drinks = [];
  List<String> _special = [];
  final Map<String, List<int>> _times = {};
  bool _timesLoaded = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.name);
    _age = TextEditingController(text: widget.age?.toString() ?? '');
    _status = TextEditingController(text: widget.bedStatus);
    _bed = TextEditingController(text: widget.bedCode);
    _notes = TextEditingController(text: widget.notes);
    _conditionItem = TextEditingController();
    _medicineItem = TextEditingController();
    _foodItem = TextEditingController();
    _drinkItem = TextEditingController();
    _specialItem = TextEditingController();
    _conditions = List.of(widget.conditions);
    _medications = List.of(widget.medications);
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _status.dispose();
    _bed.dispose();
    _notes.dispose();
    _conditionItem.dispose();
    _medicineItem.dispose();
    _foodItem.dispose();
    _drinkItem.dispose();
    _specialItem.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timesLoaded) return;
    _timesLoaded = true;
    final patientId = AppScope.of(context).patientId;
    if (patientId == null) return;
    final session = SessionScope.of(context);
    session.loadMedicineTimes(patientId).then((times) {
      if (!mounted) return;
      setState(() {
        for (final time in times) {
          final minutes = _times.putIfAbsent(time.name, () => []);
          if (!minutes.contains(time.minuteOfDay)) minutes.add(time.minuteOfDay);
          minutes.sort();
        }
      });
    });
    session.loadMenu(patientId).then((menu) {
      if (!mounted) return;
      final source = menu.isEmpty
          ? [
              for (final item in standardMenu)
                MenuItem(name: item.name, category: item.category),
            ]
          : menu;
      setState(() {
        _food = _namesFor(source, 'food');
        _drinks = _namesFor(source, 'drink');
        _special = _namesFor(source, 'special');
      });
    });
  }

  Future<void> _save() async {
    final ageText = _age.text.trim();
    final age = ageText.isEmpty ? null : int.tryParse(ageText);
    if (ageText.isNotEmpty && (age == null || age < 0 || age > 130)) {
      setState(() => _error = 'กรุณาใส่อายุเป็นตัวเลข');
      return;
    }
    final conditions = _withPending(_conditions, _conditionItem.text);
    final medications = _withPending(_medications, _medicineItem.text);
    final food = _withPending(_food, _foodItem.text);
    final drinks = _withPending(_drinks, _drinkItem.text);
    final special = _withPending(_special, _specialItem.text);
    setState(() {
      _busy = true;
      _error = null;
      _conditions = conditions;
      _medications = medications;
      _food = food;
      _drinks = drinks;
      _special = special;
    });
    final session = SessionScope.of(context);
    try {
      await session.saveHealth(
        fullName: _name.text,
        age: age,
        bedCode: _bed.text,
        bedStatus: _status.text,
        conditions: conditions,
        medications: medications,
        notes: _notes.text,
        newPassword: '',
      );
      await session.saveMedicineTimes([
        for (final name in medications)
          for (final minute in _times[name] ?? const <int>[])
            MedicineTime(name: name, minuteOfDay: minute),
      ]);
      await session.saveMenu([
        for (final name in food) MenuItem(name: name, category: 'food'),
        for (final name in drinks) MenuItem(name: name, category: 'drink'),
        for (final name in special) MenuItem(name: name, category: 'special'),
      ]);
      if (mounted) {
        _conditionItem.clear();
        _medicineItem.clear();
        _foodItem.clear();
        _drinkItem.clear();
        _specialItem.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('บันทึกข้อมูลสุขภาพแล้ว')),
        );
        widget.onSaved?.call();
      }
    } on CareException catch (error) {
      setState(() => _error = error.message);
    } catch (_) {
      setState(() => _error = 'บันทึกไม่สำเร็จ');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<String> _namesFor(List<MenuItem> items, String category) {
    return [
      for (final item in items)
        if (item.category == category) item.name,
    ];
  }

  List<String> _withPending(List<String> items, String pending) {
    final value = pending.trim();
    if (value.isEmpty || items.contains(value)) return List.of(items);
    return [...items, value];
  }

  void _addItem(List<String> items, TextEditingController field) {
    final value = field.text.trim();
    if (value.isEmpty) return;
    setState(() {
      if (!items.contains(value)) items.add(value);
      field.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 20, 4),
            child: Row(
              children: [
                if (widget.onCancel != null)
                  IconButton(
                    tooltip: 'กลับ',
                    onPressed: _busy ? null : widget.onCancel,
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 18,
                      color: AppColors.navy,
                    ),
                  ),
                const Expanded(
                  child: Text(
                    'แก้ไขข้อมูล',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'กดเพิ่มในแต่ละหมวด แล้วกดบันทึกครั้งเดียว',
                style: TextStyle(fontSize: 14, color: AppColors.muted),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              children: [
                _section(
                  title: 'ข้อมูลคนไข้',
                  child: Column(
                    children: [
                      _box(_name, 'ชื่อ'),
                      const SizedBox(height: 12),
                      _box(_age, 'อายุ', keyboard: TextInputType.number),
                      const SizedBox(height: 12),
                      BedCodeField(controller: _bed),
                      const SizedBox(height: 12),
                      _box(_status, 'สถานะ'),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _section(
                  title: 'โรคประจำตัว',
                  child: _itemEditor(
                    items: _conditions,
                    field: _conditionItem,
                    hint: 'ชื่อโรค',
                  ),
                ),
                const SizedBox(height: 12),
                _section(
                  title: 'ยาที่ใช้ประจำ',
                  subtitle: 'เพิ่มเวลาได้หลายรอบ แจ้งทั้งผู้ดูแลและคนไข้',
                  child: _medicineEditor(),
                ),
                const SizedBox(height: 12),
                _section(
                  title: 'เมนูอาหาร',
                  subtitle: 'คนไข้เห็นแยกตามสีหมวดนี้',
                  child: Column(
                    children: [
                      for (final group in foodGroups) ...[
                        _menuGroup(group),
                        if (group != foodGroups.last) const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _section(
                  title: 'โน้ต',
                  child: TextField(
                    controller: _notes,
                    minLines: 3,
                    maxLines: 5,
                    decoration: _decoration('รายละเอียดเพิ่มเติม'),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text(
                _error!,
                style: const TextStyle(color: AppColors.emergencyButton),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton(
                onPressed: _busy ? null : _save,
                child: Text(
                  _busy ? 'กำลังบันทึก' : 'บันทึก',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section({
    required String title,
    required Widget child,
    String? subtitle,
  }) {
    return SoftSurface(
      radius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 13, height: 1.35, color: AppColors.muted),
            ),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _menuGroup(FoodGroup group) {
    final (items, field) = switch (group.id) {
      'drink' => (_drinks, _drinkItem),
      'special' => (_special, _specialItem),
      _ => (_food, _foodItem),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: group.background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(group.icon, color: group.accent, size: 20),
              const SizedBox(width: 8),
              Text(
                group.title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _itemEditor(items: items, field: field, hint: 'เพิ่มในหมวดนี้'),
        ],
      ),
    );
  }

  Widget _itemEditor({
    required List<String> items,
    required TextEditingController field,
    required String hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('ยังไม่มีรายการ', style: TextStyle(color: AppColors.muted)),
          ),
        for (final item in items)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.only(left: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'ลบ',
                  onPressed: () => setState(() => items.remove(item)),
                  icon: const Icon(Icons.close_rounded, color: AppColors.muted),
                ),
              ],
            ),
          ),
        _addRow(field, hint, () => _addItem(items, field)),
      ],
    );
  }

  Widget _medicineEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_medications.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('ยังไม่มียา', style: TextStyle(color: AppColors.muted)),
          ),
        for (final item in _medications)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(14, 8, 4, 10),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'ลบยา',
                      onPressed: () => setState(() {
                        _medications.remove(item);
                        _times.remove(item);
                      }),
                      icon: const Icon(Icons.close_rounded, color: AppColors.muted),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final minute in _times[item] ?? const <int>[])
                      InputChip(
                        label: Text(_clock(minute)),
                        onDeleted: () => setState(() {
                          _times[item]?.remove(minute);
                        }),
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.schedule_rounded, size: 18),
                      label: const Text('เพิ่มเวลา'),
                      onPressed: () => _addTime(item),
                    ),
                  ],
                ),
              ],
            ),
          ),
        _addRow(_medicineItem, 'ชื่อยา', () => _addItem(_medications, _medicineItem)),
      ],
    );
  }

  Widget _addRow(TextEditingController field, String hint, VoidCallback onAdd) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: field,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onAdd(),
            decoration: _decoration(hint),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: onAdd,
            child: const Text('เพิ่ม'),
          ),
        ),
      ],
    );
  }

  Future<void> _addTime(String name) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null) return;
    final minute = picked.hour * 60 + picked.minute;
    setState(() {
      final minutes = _times.putIfAbsent(name, () => []);
      if (!minutes.contains(minute)) minutes.add(minute);
      minutes.sort();
    });
  }

  String _clock(int minute) {
    final hour = (minute ~/ 60).toString().padLeft(2, '0');
    final rest = (minute % 60).toString().padLeft(2, '0');
    return '$hour:$rest';
  }

  Widget _box(TextEditingController controller, String label, {TextInputType? keyboard}) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      decoration: _decoration(label),
    );
  }

  InputDecoration _decoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.line),
      ),
    );
  }
}
