import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:bed_care/state/app_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CareException implements Exception {
  CareException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PatientRecord {
  const PatientRecord({
    required this.id,
    required this.fullName,
    required this.age,
    required this.bedCode,
    required this.bedStatus,
    required this.conditions,
    required this.medications,
    required this.notes,
    required this.stepDegrees,
    this.presetHead = 30,
    this.presetFoot = 0,
    this.dayStatus,
    this.dayStatusOn,
  });

  final String id;
  final String fullName;
  final int? age;
  final String bedCode;
  final String bedStatus;
  final List<String> conditions;
  final List<String> medications;
  final String notes;
  final int stepDegrees;
  final int presetHead;
  final int presetFoot;
  final String? dayStatus;
  final String? dayStatusOn;

  factory PatientRecord.fromRow(Map<String, dynamic> row, {int step = 5}) {
    return PatientRecord(
      id: row['id'] as String,
      fullName: row['full_name'] as String? ?? '',
      age: row['age'] as int?,
      bedCode: row['bed_number'] as String? ?? '',
      bedStatus: row['bed_status'] as String? ?? '',
      conditions: _strings(row['conditions']),
      medications: _strings(row['medications']),
      notes: row['medical_notes'] as String? ?? '',
      stepDegrees: AppState.isValidStep(step) ? step : 5,
      presetHead: _angle(row['preset_head'], 30, AppState.headMax),
      presetFoot: _angle(row['preset_foot'], 0, AppState.footMax),
      dayStatus: row['day_status'] as String?,
      dayStatusOn: row['day_status_on'] as String?,
    );
  }
}

class MedicineTime {
  const MedicineTime({required this.name, required this.minuteOfDay});

  final String name;
  final int minuteOfDay;
}

enum CareTaskKind { meal, turn, other }

class CareTask {
  const CareTask({
    this.id,
    required this.kind,
    required this.minuteOfDay,
    this.label = '',
  });

  final String? id;
  final CareTaskKind kind;
  final int minuteOfDay;
  final String label;

  String get title {
    return switch (kind) {
      CareTaskKind.meal => 'กินข้าว',
      CareTaskKind.turn => 'พลิกตัว',
      CareTaskKind.other => label.trim().isEmpty ? 'งานดูแล' : label.trim(),
    };
  }
}

class DueCareTask {
  const DueCareTask({required this.task, required this.dueOn});

  final CareTask task;
  final String dueOn;
}

class CareTaskAlarm {
  const CareTaskAlarm({
    required this.patientId,
    required this.patientName,
    required this.task,
  });

  final String patientId;
  final String patientName;
  final CareTask task;
}

class MedicineAlarm {
  const MedicineAlarm({
    required this.patientName,
    required this.name,
    required this.minuteOfDay,
  });

  final String patientName;
  final String name;
  final int minuteOfDay;
}

class TurnClock {
  const TurnClock({required this.patientId, required this.name, this.lastTurned});

  final String patientId;
  final String name;
  final DateTime? lastTurned;
}

class DueMedicine {
  const DueMedicine({
    required this.scheduleId,
    required this.name,
    required this.minuteOfDay,
    required this.dueOn,
  });

  final String scheduleId;
  final String name;
  final int minuteOfDay;
  final String dueOn;
}

class EmergencyAlert {
  const EmergencyAlert({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.bedCode,
  });

  final String id;
  final String patientId;
  final String patientName;
  final String bedCode;
}

class MenuItem {
  const MenuItem({required this.name, required this.category});

  final String name;
  final String category;
}

class FoodOrder {
  const FoodOrder({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.bedCode,
    required this.items,
  });

  final String id;
  final String patientId;
  final String patientName;
  final String bedCode;
  final List<String> items;
}

class BedHourCount {
  const BedHourCount({required this.slot, required this.count});

  final int slot;
  final int count;
}

class CareReply {
  const CareReply({
    required this.id,
    required this.kind,
    required this.title,
  });

  final String id;
  final String kind;
  final String title;

  bool get emergency => kind == 'emergency';

  List<String> get items => _orderItems(title);
}

class AccountProfile {
  const AccountProfile({
    required this.role,
    required this.fullName,
    required this.email,
    required this.controlStep,
    required this.displaySize,
    required this.buttonSound,
    required this.buttonSoundLevel,
  });

  final String role;
  final String fullName;
  final String email;
  final int controlStep;
  final DisplaySize displaySize;
  final bool buttonSound;
  final ButtonSoundLevel buttonSoundLevel;
}

class CareApi {
  CareApi(this.client);

  final SupabaseClient client;

  Future<void> createCaregiver({
    required String fullName,
    required String email,
    required String password,
  }) async {
    await _invoke('create-caregiver', {
      'fullName': fullName,
      'email': email,
      'password': password,
    });
  }

  Future<void> signInCaregiver({
    required String email,
    required String password,
  }) {
    return client.auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  Future<void> signInPatient({
    required String fullName,
    required String password,
  }) async {
    final data = await _invoke('resolve-patient', {'fullName': fullName});
    final email = data['email'];
    if (email is! String || email.isEmpty) {
      throw CareException('ไม่พบบัญชีนี้');
    }
    try {
      await client.auth.signInWithPassword(email: email, password: password);
    } on AuthException {
      throw CareException('ชื่อหรือรหัสผ่านไม่ถูกต้อง');
    }
  }

  Future<void> signOut() => client.auth.signOut();

  Future<AccountProfile> loadAccount() async {
    final user = client.auth.currentUser;
    if (user == null) throw CareException('กรุณาเข้าสู่ระบบใหม่');
    final row = await client
        .from('users')
        .select(
          'role, full_name, email, control_step, display_size, button_sound, button_sound_level',
        )
        .eq('id', user.id)
        .single();
    final step = row['control_step'] as int? ?? 5;
    return AccountProfile(
      role: row['role'] as String? ?? '',
      fullName: row['full_name'] as String? ?? '',
      email: row['email'] as String? ?? user.email ?? '',
      controlStep: AppState.isValidStep(step) ? step : 5,
      displaySize: DisplaySize.parse(row['display_size'] as String?),
      buttonSound: row['button_sound'] as bool? ?? true,
      buttonSoundLevel: ButtonSoundLevel.parse(
        row['button_sound_level'] as String?,
      ),
    );
  }

  Future<List<PatientRecord>> loadPatients() async {
    final rows = await client
        .from('patients')
        .select(
          'id, full_name, age, bed_number, bed_status, conditions, medications, medical_notes, preset_head, preset_foot, day_status, day_status_on',
        )
        .order('full_name');
    final records = rows.map((row) => PatientRecord.fromRow(row)).toList();
    final steps = await _stepsFor(records.map((record) => record.bedCode));
    return [
      for (final record in records)
        PatientRecord(
          id: record.id,
          fullName: record.fullName,
          age: record.age,
          bedCode: record.bedCode,
          bedStatus: record.bedStatus,
          conditions: record.conditions,
          medications: record.medications,
          notes: record.notes,
          stepDegrees: steps[record.bedCode] ?? record.stepDegrees,
          presetHead: record.presetHead,
          presetFoot: record.presetFoot,
          dayStatus: record.dayStatus,
          dayStatusOn: record.dayStatusOn,
        ),
    ];
  }

  Future<PatientRecord?> loadOwnPatient() async {
    final user = client.auth.currentUser;
    if (user == null) return null;
    final rows = await client
        .from('patients')
        .select(
          'id, full_name, age, bed_number, bed_status, conditions, medications, medical_notes, preset_head, preset_foot, day_status, day_status_on',
        )
        .eq('user_id', user.id)
        .limit(1);
    if (rows.isEmpty) return null;
    final record = PatientRecord.fromRow(rows.first);
    final steps = await _stepsFor([record.bedCode]);
    return PatientRecord(
      id: record.id,
      fullName: record.fullName,
      age: record.age,
      bedCode: record.bedCode,
      bedStatus: record.bedStatus,
      conditions: record.conditions,
      medications: record.medications,
      notes: record.notes,
      stepDegrees: steps[record.bedCode] ?? record.stepDegrees,
      presetHead: record.presetHead,
      presetFoot: record.presetFoot,
      dayStatus: record.dayStatus,
      dayStatusOn: record.dayStatusOn,
    );
  }

  Future<void> createPatient({
    required String fullName,
    required String password,
    required String bedCode,
  }) async {
    await _invoke('create-patient', {
      'fullName': fullName,
      'password': password,
      'bedCode': bedCode,
    });
  }

  Future<void> saveHealth({
    required String patientId,
    required String fullName,
    required int? age,
    required String bedCode,
    required String bedStatus,
    required List<String> conditions,
    required List<String> medications,
    required String notes,
    required int step,
  }) async {
    try {
      await client.from('patients').update({
        'full_name': fullName,
        'age': age,
        'bed_number': bedCode,
        'bed_status': bedStatus,
        'conditions': conditions,
        'medications': medications,
        'medical_notes': notes,
      }).eq('id', patientId).select().single();
    } on PostgrestException catch (error) {
      throw CareException(_writeError(error));
    }
    await client.from('bed_state').upsert({
      'bed_code': bedCode,
      'step_degrees': step,
    }, onConflict: 'bed_code', ignoreDuplicates: true);
  }

  Future<void> setCaregiverStep(int step) async {
    final user = client.auth.currentUser;
    if (user == null) throw CareException('กรุณาเข้าสู่ระบบใหม่');
    await client.from('users').update({'control_step': step}).eq('id', user.id);
  }

  Future<void> setButtonSound(bool enabled) async {
    final user = client.auth.currentUser;
    if (user == null) throw CareException('กรุณาเข้าสู่ระบบใหม่');
    try {
      await client.from('users').update({'button_sound': enabled}).eq('id', user.id);
    } on PostgrestException {
      throw CareException('บันทึกเสียงปุ่มไม่สำเร็จ');
    }
  }

  Future<void> setButtonSoundLevel(ButtonSoundLevel level) async {
    final user = client.auth.currentUser;
    if (user == null) throw CareException('กรุณาเข้าสู่ระบบใหม่');
    try {
      await client
          .from('users')
          .update({'button_sound_level': level.storageValue})
          .eq('id', user.id);
    } on PostgrestException {
      throw CareException('บันทึกระดับเสียงไม่สำเร็จ');
    }
  }

  Future<void> setDisplaySize(DisplaySize size) async {
    final user = client.auth.currentUser;
    if (user == null) throw CareException('กรุณาเข้าสู่ระบบใหม่');
    try {
      await client
          .from('users')
          .update({'display_size': size.storageValue})
          .eq('id', user.id);
    } on PostgrestException {
      throw CareException('บันทึกขนาดตัวอักษรไม่สำเร็จ');
    }
  }

  Future<void> setPatientStep({
    required String bedCode,
    required int step,
  }) async {
    await client.from('bed_state').upsert({
      'bed_code': bedCode,
      'step_degrees': step,
    }, onConflict: 'bed_code');
  }

  Future<void> setPatientPassword({
    required String patientId,
    required String password,
  }) async {
    await _invoke('set-patient-password', {
      'patientId': patientId,
      'password': password,
    });
  }

  Future<void> logBed({required String patientId, required String title}) async {
    await client.from('patient_activities').insert({
      'client_id': _uuid(),
      'patient_id': patientId,
      'kind': 'bed',
      'title': title,
      'occurred_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> logEmergency({required String patientId}) async {
    try {
      await client.from('patient_activities').insert({
        'client_id': _uuid(),
        'patient_id': patientId,
        'kind': 'emergency',
        'title': 'ขอความช่วยเหลือ',
        'occurred_at': DateTime.now().toUtc().toIso8601String(),
      });
    } on PostgrestException {
      throw CareException('ส่งเรื่องไม่สำเร็จ');
    }
  }

  Future<List<EmergencyAlert>> loadOpenEmergencies() async {
    final rows = await client
        .from('patient_activities')
        .select('id, patient_id, patients(full_name, bed_number)')
        .eq('kind', 'emergency')
        .isFilter('acknowledged_at', null)
        .order('occurred_at');
    return [
      for (final row in rows)
        if (row['id'] is String && row['patient_id'] is String)
          EmergencyAlert(
            id: row['id'] as String,
            patientId: row['patient_id'] as String,
            patientName: _patientField(row['patients'], 'full_name', 'คนไข้'),
            bedCode: _patientField(row['patients'], 'bed_number', ''),
          ),
    ];
  }

  Future<List<MenuItem>> loadMenu(String patientId) async {
    final rows = await client
        .from('patient_menu_items')
        .select('name, category')
        .eq('patient_id', patientId)
        .order('created_at');
    return [
      for (final row in rows)
        if (row['name'] is String && (row['name'] as String).trim().isNotEmpty)
          MenuItem(
            name: (row['name'] as String).trim(),
            category: row['category'] is String ? row['category'] as String : 'food',
          ),
    ];
  }

  Future<void> replaceMenu({
    required String patientId,
    required List<MenuItem> items,
  }) async {
    final existing = await client
        .from('patient_menu_items')
        .select('id, name, category')
        .eq('patient_id', patientId);
    final wanted = {for (final item in items) item.name: item.category};
    final kept = <String>{};
    for (final row in existing) {
      final name = row['name'];
      final id = row['id'];
      if (name is! String || id is! String) continue;
      if (wanted[name] == row['category']) {
        kept.add(name);
      } else {
        await client.from('patient_menu_items').delete().eq('id', id);
      }
    }
    for (final item in items) {
      if (kept.contains(item.name)) continue;
      await client.from('patient_menu_items').insert({
        'patient_id': patientId,
        'name': item.name,
        'category': item.category,
      });
    }
  }

  Future<void> logFoodOrder({
    required String patientId,
    required List<String> items,
  }) async {
    final label = items.join(' · ');
    try {
      await client.from('patient_activities').insert({
        'client_id': _uuid(),
        'patient_id': patientId,
        'kind': 'food',
        'title': label,
        'subtitle': label,
        'occurred_at': DateTime.now().toUtc().toIso8601String(),
      });
    } on PostgrestException {
      throw CareException('ส่งออเดอร์ไม่สำเร็จ');
    }
  }

  Future<List<FoodOrder>> loadOpenFoodOrders() async {
    final rows = await client
        .from('patient_activities')
        .select('id, patient_id, title, patients(full_name, bed_number)')
        .eq('kind', 'food')
        .isFilter('acknowledged_at', null)
        .order('occurred_at');
    return [
      for (final row in rows)
        if (row['id'] is String && row['patient_id'] is String)
          FoodOrder(
            id: row['id'] as String,
            patientId: row['patient_id'] as String,
            patientName: _patientField(row['patients'], 'full_name', 'คนไข้'),
            bedCode: _patientField(row['patients'], 'bed_number', ''),
            items: _orderItems(row['title'] as String?),
          ),
    ];
  }

  Future<void> acknowledgeEmergency(String id) async {
    try {
      final rows = await client
          .from('patient_activities')
          .update({
            'acknowledged_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', id)
          .select('id');
      if (rows.isEmpty) throw CareException('รับทราบไม่สำเร็จ');
    } on PostgrestException {
      throw CareException('รับทราบไม่สำเร็จ');
    }
  }

  Future<List<CareReply>> loadCareReplies() async {
    final rows = await client
        .from('patient_activities')
        .select('id, kind, title')
        .inFilter('kind', ['emergency', 'food'])
        .not('acknowledged_at', 'is', null)
        .isFilter('patient_seen_at', null)
        .order('acknowledged_at');
    final loaded = [
      for (final row in rows)
        if (row['id'] is String)
          CareReply(
            id: row['id'] as String,
            kind: row['kind'] as String? ?? '',
            title: row['title'] as String? ?? '',
          ),
    ];
    return [
      for (final reply in loaded)
        if (reply.emergency) reply,
      for (final reply in loaded)
        if (!reply.emergency) reply,
    ];
  }

  Future<void> markCareReplySeen(String id) async {
    try {
      final rows = await client
          .from('patient_activities')
          .update({
            'patient_seen_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', id)
          .select('id');
      if (rows.isEmpty) throw CareException('บันทึกไม่สำเร็จ');
    } on PostgrestException {
      throw CareException('บันทึกไม่สำเร็จ');
    }
  }

  Future<List<MedicineTime>> loadMedicineTimes(String patientId) async {
    final rows = await client
        .from('medication_schedules')
        .select('medication_name, minute_of_day')
        .eq('patient_id', patientId)
        .order('minute_of_day');
    return [
      for (final row in rows)
        if (row['medication_name'] is String && row['minute_of_day'] is int)
          MedicineTime(
            name: row['medication_name'] as String,
            minuteOfDay: row['minute_of_day'] as int,
          ),
    ];
  }

  Future<void> replaceMedicineTimes({
    required String patientId,
    required List<MedicineTime> times,
  }) async {
    final existing = await client
        .from('medication_schedules')
        .select('id, medication_name, minute_of_day')
        .eq('patient_id', patientId);
    final wanted = {
      for (final time in times) '${time.name}|${time.minuteOfDay}',
    };
    for (final row in existing) {
      final key = '${row['medication_name']}|${row['minute_of_day']}';
      if (!wanted.contains(key) && row['id'] is String) {
        await client.from('medication_schedules').delete().eq('id', row['id']);
      }
    }
    final have = {
      for (final row in existing) '${row['medication_name']}|${row['minute_of_day']}',
    };
    for (final time in times) {
      final key = '${time.name}|${time.minuteOfDay}';
      if (have.contains(key)) continue;
      await client.from('medication_schedules').insert({
        'patient_id': patientId,
        'medication_name': time.name,
        'minute_of_day': time.minuteOfDay,
      });
    }
  }

  Future<List<CareTask>> loadCareTasks(String patientId) async {
    final rows = await client
        .from('care_tasks')
        .select('id, kind, label, minute_of_day')
        .eq('patient_id', patientId)
        .order('minute_of_day', ascending: true);
    final tasks = [
      for (final row in rows)
        if (_careTask(row) != null) _careTask(row)!,
    ]..sort((a, b) => a.minuteOfDay.compareTo(b.minuteOfDay));
    return tasks;
  }

  Future<void> replaceCareTasks({
    required String patientId,
    required List<CareTask> tasks,
  }) async {
    final clean = [
      for (final task in tasks)
        if (task.minuteOfDay >= 0 &&
            task.minuteOfDay < 1440 &&
            (task.kind != CareTaskKind.other || task.label.trim().isNotEmpty))
          CareTask(
            id: task.id,
            kind: task.kind,
            minuteOfDay: task.minuteOfDay,
            label: task.kind == CareTaskKind.other ? task.label.trim() : '',
          ),
    ];
    final existing = await client
        .from('care_tasks')
        .select('id')
        .eq('patient_id', patientId);
    final keep = {for (final task in clean) if (task.id != null) task.id!};
    for (final row in existing) {
      final id = row['id'];
      if (id is String && !keep.contains(id)) {
        await client.from('care_tasks').delete().eq('id', id);
      }
    }
    for (final task in clean) {
      final payload = {
        'patient_id': patientId,
        'kind': task.kind.name,
        'label': task.label,
        'minute_of_day': task.minuteOfDay,
      };
      if (task.id == null) {
        await client.from('care_tasks').insert(payload);
      } else {
        await client.from('care_tasks').update(payload).eq('id', task.id!);
      }
    }
  }

  Future<List<DueCareTask>> loadDueCareTasks(String patientId) async {
    final now = DateTime.now();
    final dueOn = _dayKey(now);
    final minuteNow = now.hour * 60 + now.minute;
    final tasks = await loadCareTasks(patientId);
    final checks = await client
        .from('care_task_checks')
        .select('task_id')
        .eq('patient_id', patientId)
        .eq('due_on', dueOn);
    final done = {
      for (final row in checks)
        if (row['task_id'] is String) row['task_id'] as String,
    };
    return [
      for (final task in tasks)
        if (task.id != null &&
            task.minuteOfDay <= minuteNow &&
            !done.contains(task.id))
          DueCareTask(task: task, dueOn: dueOn),
    ];
  }

  Future<void> saveDayStatus({
    required String patientId,
    required String status,
    required String dueOn,
  }) async {
    try {
      await client.from('patients').update({
        'day_status': status,
        'day_status_on': dueOn,
      }).eq('id', patientId);
    } on PostgrestException {
      throw CareException('บันทึกสถานะวันนี้ไม่สำเร็จ');
    }
  }

  Future<List<MedicineAlarm>> loadMedicineAlarms() async {
    final rows = await client
        .from('medication_schedules')
        .select('medication_name, minute_of_day, patients(full_name)')
        .order('minute_of_day', ascending: true);
    return [
      for (final row in rows)
        if (row['medication_name'] is String && row['minute_of_day'] is int)
          MedicineAlarm(
            patientName: _patientField(row['patients'], 'full_name', 'คนไข้'),
            name: row['medication_name'] as String,
            minuteOfDay: row['minute_of_day'] as int,
          ),
    ];
  }

  Future<List<CareTaskAlarm>> loadCareTaskAlarms() async {
    final rows = await client
        .from('care_tasks')
        .select('patient_id, kind, label, minute_of_day, patients(full_name)')
        .order('minute_of_day', ascending: true);
    return [
      for (final row in rows)
        if (row['patient_id'] is String && _careTask(row) != null)
          CareTaskAlarm(
            patientId: row['patient_id'] as String,
            patientName: _patientField(row['patients'], 'full_name', 'คนไข้'),
            task: _careTask(row)!,
          ),
    ];
  }

  Future<void> acknowledgeCareTask({
    required String patientId,
    required DueCareTask due,
  }) async {
    final taskId = due.task.id;
    if (taskId == null) throw CareException('บันทึกไม่สำเร็จ');
    try {
      await client.from('care_task_checks').insert({
        'task_id': taskId,
        'patient_id': patientId,
        'due_on': due.dueOn,
      });
    } on PostgrestException catch (error) {
      if (error.code != '23505') throw CareException('บันทึกไม่สำเร็จ');
    }
    if (due.task.kind == CareTaskKind.turn) {
      await markTurned(patientId, record: true);
      return;
    }
    await _logActivity(patientId: patientId, kind: 'care', title: due.task.title);
  }

  Future<List<DueMedicine>> loadDueMedicines(String patientId) async {
    final now = DateTime.now();
    final dueOn = _dayKey(now);
    final minuteNow = now.hour * 60 + now.minute;
    final schedules = await client
        .from('medication_schedules')
        .select('id, medication_name, minute_of_day')
        .eq('patient_id', patientId);
    final intakes = await client
        .from('medication_intakes')
        .select('schedule_id')
        .eq('patient_id', patientId)
        .eq('due_on', dueOn);
    final taken = {
      for (final row in intakes)
        if (row['schedule_id'] is String) row['schedule_id'] as String,
    };
    return [
      for (final row in schedules)
        if (row['id'] is String &&
            row['medication_name'] is String &&
            row['minute_of_day'] is int &&
            (row['minute_of_day'] as int) <= minuteNow &&
            !taken.contains(row['id']))
          DueMedicine(
            scheduleId: row['id'] as String,
            name: row['medication_name'] as String,
            minuteOfDay: row['minute_of_day'] as int,
            dueOn: dueOn,
          ),
    ];
  }

  Future<void> acknowledgeMedicine({
    required String patientId,
    required DueMedicine dose,
  }) async {
    try {
      await client.from('medication_intakes').insert({
        'schedule_id': dose.scheduleId,
        'patient_id': patientId,
        'due_on': dose.dueOn,
      });
    } on PostgrestException catch (error) {
      if (error.code != '23505') {
        throw CareException('บันทึกการกินยาไม่สำเร็จ');
      }
    }
    await _logActivity(
      patientId: patientId,
      kind: 'medicine',
      title: 'กินยา ${dose.name}',
    );
  }

  Future<DateTime?> loadLastTurned(String patientId) async {
    final row = await client
        .from('patients')
        .select('last_turned_at')
        .eq('id', patientId)
        .single();
    final value = row['last_turned_at'];
    if (value is! String) return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  Future<void> markTurned(String patientId, {required bool record}) async {
    await client.from('patients').update({
      'last_turned_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', patientId);
    if (!record) return;
    await _logActivity(patientId: patientId, kind: 'turn', title: 'พลิกตัว');
  }

  Future<List<TurnClock>> loadTurnClocks() async {
    final rows = await client.from('patients').select('id, full_name, last_turned_at');
    return [
      for (final row in rows)
        if (row['id'] is String && row['full_name'] is String)
          TurnClock(
            patientId: row['id'] as String,
            name: row['full_name'] as String,
            lastTurned: row['last_turned_at'] is String
                ? DateTime.tryParse(row['last_turned_at'] as String)?.toLocal()
                : null,
          ),
    ];
  }

  Future<void> savePushSubscription({
    required String endpoint,
    required String p256dh,
    required String authKey,
  }) async {
    await client.rpc('save_push_subscription', params: {
      'endpoint': endpoint,
      'p256dh': p256dh,
      'auth_key': authKey,
    });
  }

  Future<void> saveWatchToken(String token) async {
    await client.rpc('save_watch_token', params: {'p_token': token});
  }

  Future<void> deleteWatchToken() async {
    await client.rpc('delete_watch_token');
  }

  Future<void> deletePushSubscriptions() async {
    final user = client.auth.currentUser;
    if (user == null) return;
    await client.from('push_subscriptions').delete().eq('user_id', user.id);
  }

  Future<void> savePreset({
    required String patientId,
    required int head,
    required int foot,
  }) async {
    try {
      await client.from('patients').update({
        'preset_head': head,
        'preset_foot': foot,
      }).eq('id', patientId);
    } on PostgrestException {
      throw CareException('บันทึกท่าเตียงไม่สำเร็จ');
    }
  }

  Future<void> _logActivity({
    required String patientId,
    required String kind,
    required String title,
  }) async {
    await client.from('patient_activities').insert({
      'client_id': _uuid(),
      'patient_id': patientId,
      'kind': kind,
      'title': title,
      'occurred_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<DateTime?> loadCameraSeen(String bedCode) async {
    try {
      final row = await client
          .from('camera_status')
          .select('last_seen')
          .eq('bed_code', bedCode)
          .maybeSingle();
      final value = row?['last_seen'];
      if (value is! String) return null;
      return DateTime.tryParse(value)?.toLocal();
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> downloadCameraFrame(String bedCode) async {
    try {
      return await client.storage.from('bed-cameras').download('$bedCode/latest.jpg');
    } catch (_) {
      return null;
    }
  }

  Future<List<BedHourCount>> loadBedHourCounts(String patientId) async {
    final rows = await client
        .from('patient_bed_hour_counts')
        .select('slot, press_count')
        .eq('patient_id', patientId)
        .order('slot');
    final counts = <BedHourCount>[];
    for (final row in rows) {
      final slot = row['slot'];
      final presses = row['press_count'];
      if (slot is! num || presses is! num) continue;
      final count = presses.toInt();
      if (count <= 0) continue;
      counts.add(BedHourCount(slot: slot.toInt(), count: count));
    }
    return counts;
  }

  Future<List<HistoryEntry>> loadHistory(String patientId) async {
    final rows = await client
        .from('patient_activities')
        .select('kind, title, occurred_at, acknowledged_at')
        .eq('patient_id', patientId)
        .order('occurred_at', ascending: false)
        .limit(100);
    return [
      for (final row in rows)
        HistoryEntry(
          kind: _kind(row['kind'] as String?),
          title: row['title'] as String? ?? '',
          timeLabel: _timeLabel(row['occurred_at'] as String?),
          status: _careStatus(row['kind'] as String?, row['acknowledged_at']),
        ),
    ];
  }

  Future<Map<String, dynamic>> _invoke(
    String name,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await client.functions.invoke(name, body: body);
      final data = response.data;
      if (data is Map<String, dynamic>) return data;
      if (data is Map) return Map<String, dynamic>.from(data);
      return {};
    } on FunctionException catch (error) {
      throw CareException(_functionError(error));
    }
  }

  Future<Map<String, int>> _stepsFor(Iterable<String> codes) async {
    final beds = codes.where((code) => code.isNotEmpty).toSet().toList();
    if (beds.isEmpty) return {};
    final rows = await client
        .from('bed_state')
        .select('bed_code, step_degrees')
        .inFilter('bed_code', beds);
    return {
      for (final row in rows)
        if (row['bed_code'] is String && row['step_degrees'] is int)
          row['bed_code'] as String: row['step_degrees'] as int,
    };
  }
}

int _angle(Object? value, int fallback, int max) {
  if (value is! int || value < 0 || value > max) return fallback;
  return value;
}

String _patientField(Object? value, String key, String fallback) {
  if (value is Map && value[key] is String) return value[key] as String;
  if (value is List && value.isNotEmpty && value.first is Map) {
    final field = (value.first as Map)[key];
    if (field is String) return field;
  }
  return fallback;
}

String? _careStatus(String? kind, Object? acknowledgedAt) {
  final received = acknowledgedAt is String && acknowledgedAt.isNotEmpty;
  return switch (kind) {
    'emergency' => received ? 'ผู้ดูแลรับทราบแล้ว' : 'รอผู้ดูแลรับทราบ',
    'food' => received ? 'ผู้ดูแลรับออเดอร์แล้ว' : 'รอผู้ดูแลรับออเดอร์',
    _ => null,
  };
}

List<String> _orderItems(String? title) {
  if (title == null || title.trim().isEmpty) return const [];
  return [
    for (final part in title.split(' · '))
      if (part.trim().isNotEmpty) part.trim(),
  ];
}

List<String> _strings(Object? value) {
  if (value is! List) return [];
  return [
    for (final item in value)
      if (item != null) item.toString(),
  ];
}

String _writeError(PostgrestException error) {
  final message = error.message.toLowerCase();
  if (error.code == '23505' && message.contains('full_name')) {
    return 'มีคนไข้ชื่อนี้แล้ว';
  }
  if (error.code == '23505' && message.contains('bed_number')) {
    return 'เตียงนี้ถูกผูกกับคนไข้แล้ว';
  }
  return 'บันทึกไม่สำเร็จ';
}

String _functionError(FunctionException error) {
  final details = error.details;
  if (details is Map && details['error'] is String) {
    return details['error'] as String;
  }
  if (details is String && details.isNotEmpty) {
    try {
      final decoded = jsonDecode(details);
      if (decoded is Map && decoded['error'] is String) {
        return decoded['error'] as String;
      }
    } catch (_) {
      if (details.contains('ไม่') || details.contains('กรุณา')) return details;
    }
  }
  if (error.status == 401) return 'กรุณาเข้าสู่ระบบใหม่';
  return 'ทำรายการไม่สำเร็จ';
}

HistoryKind _kind(String? value) {
  return switch (value) {
    'food' => HistoryKind.food,
    'emergency' => HistoryKind.emergency,
    'medicine' => HistoryKind.medicine,
    'turn' => HistoryKind.turn,
    'care' => HistoryKind.care,
    _ => HistoryKind.bed,
  };
}

CareTask? _careTask(Map<String, dynamic> row) {
  final minute = row['minute_of_day'];
  if (minute is! int) return null;
  final kind = switch (row['kind']) {
    'turn' => CareTaskKind.turn,
    'other' => CareTaskKind.other,
    'meal' => CareTaskKind.meal,
    _ => null,
  };
  if (kind == null) return null;
  return CareTask(
    id: row['id'] as String?,
    kind: kind,
    minuteOfDay: minute,
    label: row['label'] as String? ?? '',
  );
}

String _dayKey(DateTime time) {
  final month = time.month.toString().padLeft(2, '0');
  final day = time.day.toString().padLeft(2, '0');
  return '${time.year}-$month-$day';
}

String _timeLabel(String? value) {
  final time = DateTime.tryParse(value ?? '')?.toLocal();
  if (time == null) return '';
  final now = DateTime.now();
  final day = DateTime(time.year, time.month, time.day);
  final today = DateTime(now.year, now.month, now.day);
  final prefix = day == today
      ? 'วันนี้'
      : day == today.subtract(const Duration(days: 1))
      ? 'เมื่อวาน'
      : '${time.day}/${time.month}';
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$prefix $hour:$minute น.';
}

String _uuid() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int value) => value.toRadixString(16).padLeft(2, '0');
  final text = bytes.map(hex).join();
  return '${text.substring(0, 8)}-${text.substring(8, 12)}-'
      '${text.substring(12, 16)}-${text.substring(16, 20)}-${text.substring(20)}';
}
