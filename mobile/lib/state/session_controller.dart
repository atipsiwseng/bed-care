import 'dart:async';

import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/notifications/device_alerts.dart';
import 'package:bed_care/state/app_state.dart';
import 'package:bed_care/state/bed_link.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum SessionPhase { loading, signedOut, ready }

class SessionController extends ChangeNotifier {
  SessionController({
    required this.state,
    required this.link,
    CareApi? api,
  }) : api = api ?? CareApi(Supabase.instance.client);

  final AppState state;
  final BedLink link;
  final CareApi api;

  SessionPhase phase = SessionPhase.loading;
  String email = '';
  String accountName = '';
  List<PatientRecord> patients = [];
  List<EmergencyAlert> openAlerts = [];
  List<FoodOrder> openFoodOrders = [];
  List<CareReply> careReplies = [];
  List<DueMedicine> dueMedicines = [];
  List<DueCareTask> dueCareTasks = [];
  bool turnDue = false;
  DateTime? lastTurnedAt;
  String? dayStatus;
  String? dayStatusOn;
  String? error;
  StreamSubscription<AuthState>? _auth;
  Timer? _profileTimer;
  Timer? _alertTimer;
  Timer? _reminderTimer;
  DateTime? _lastEmergencyAt;
  int _loadSerial = 0;
  int _historySerial = 0;

  Future<void> start() async {
    state.onBedRecorded = (title) {
      final patientId = state.patientId;
      if (patientId == null) return;
      unawaited(api.logBed(patientId: patientId, title: title));
    };
    _auth = Supabase.instance.client.auth.onAuthStateChange.listen((event) {
      unawaited(_apply(event.session));
    });
  }

  Future<void> createCaregiver({
    required String fullName,
    required String email,
    required String password,
  }) async {
    await api.createCaregiver(
      fullName: fullName,
      email: email,
      password: password,
    );
    await api.signInCaregiver(email: email, password: password);
  }

  Future<void> signInCaregiver({
    required String email,
    required String password,
  }) async {
    try {
      await api.signInCaregiver(email: email, password: password);
    } on AuthException {
      throw CareException('อีเมลหรือรหัสผ่านไม่ถูกต้อง');
    }
  }

  Future<void> signInPatient({
    required String fullName,
    required String password,
  }) {
    return api.signInPatient(fullName: fullName, password: password);
  }

  Future<void> createPatient({
    required String fullName,
    required String password,
    required String bedCode,
  }) async {
    final name = fullName.trim().replaceAll(RegExp(r'\s+'), ' ');
    final code = bedCode.trim().toUpperCase();
    _ensureBedFree(code);
    await api.createPatient(
      fullName: name,
      password: password,
      bedCode: code,
    );
    await _loadCaregiver(selectFirstNew: true, preferredName: name);
  }

  void _ensureBedFree(String code, {String? exceptId}) {
    for (final patient in patients) {
      if (patient.id == exceptId) continue;
      if (patient.bedCode.toUpperCase() != code) continue;
      final name = patient.fullName.isEmpty ? 'คนไข้คนอื่น' : patient.fullName;
      throw CareException('เตียงนี้ถูกผูกกับ $name แล้ว');
    }
  }

  Future<void> selectPatient(PatientRecord patient) async {
    _show(patient);
    if (state.bedCode.isEmpty) {
      await link.stop();
    } else {
      await link.start();
    }
    await refreshHistory();
    unawaited(refreshReminders());
  }

  Future<void> setDisplaySize(DisplaySize size) async {
    if (state.caregiverMode) return;
    final previous = state.displaySize;
    state.setDisplaySize(size);
    try {
      await api.setDisplaySize(size);
    } catch (error) {
      state.setDisplaySize(previous);
      if (error is CareException) rethrow;
      throw CareException('บันทึกขนาดตัวอักษรไม่สำเร็จ');
    }
  }

  Future<void> setButtonSound(bool enabled) async {
    if (state.caregiverMode) return;
    final previous = state.buttonSound;
    state.setButtonSound(enabled);
    try {
      await api.setButtonSound(enabled);
    } catch (error) {
      state.setButtonSound(previous);
      if (error is CareException) rethrow;
      throw CareException('บันทึกเสียงปุ่มไม่สำเร็จ');
    }
  }

  Future<void> setButtonSoundLevel(ButtonSoundLevel level) async {
    if (state.caregiverMode) return;
    final previous = state.buttonSoundLevel;
    state.setButtonSoundLevel(level);
    try {
      await api.setButtonSoundLevel(level);
    } catch (error) {
      state.setButtonSoundLevel(previous);
      if (error is CareException) rethrow;
      throw CareException('บันทึกระดับเสียงไม่สำเร็จ');
    }
  }

  Future<void> setCaregiverStep(int step) async {
    final previous = state.stepDegrees;
    state.setStepDegrees(step);
    try {
      await api.setCaregiverStep(step);
    } catch (_) {
      state.setStepDegrees(previous);
      throw CareException('บันทึกระยะของผู้ดูแลไม่สำเร็จ');
    }
  }

  Future<void> setPatientStep(int step) async {
    final bedCode = state.bedCode;
    if (bedCode.isEmpty) return;
    final previous = state.patientStep;
    state.setPatientStep(step);
    try {
      await api.setPatientStep(bedCode: bedCode, step: step);
    } catch (_) {
      state.setPatientStep(previous);
      throw CareException('บันทึกระยะของคนไข้ไม่สำเร็จ');
    }
    final patientId = state.patientId;
    patients = [
      for (final patient in patients)
        if (patient.id == patientId)
          PatientRecord(
            id: patient.id,
            fullName: patient.fullName,
            age: patient.age,
            bedCode: patient.bedCode,
            bedStatus: patient.bedStatus,
            conditions: patient.conditions,
            medications: patient.medications,
            notes: patient.notes,
            stepDegrees: step,
            presetHead: patient.presetHead,
            presetFoot: patient.presetFoot,
            dayStatus: patient.dayStatus,
            dayStatusOn: patient.dayStatusOn,
          )
        else
          patient,
    ];
    notifyListeners();
  }

  Future<void> saveHealth({
    required String fullName,
    required int? age,
    required String bedCode,
    required String bedStatus,
    required List<String> conditions,
    required List<String> medications,
    required String notes,
    required String newPassword,
  }) async {
    final patientId = state.patientId;
    if (patientId == null) throw CareException('ยังไม่ได้เลือกคนไข้');
    final name = fullName.trim().replaceAll(RegExp(r'\s+'), ' ');
    final code = bedCode.trim().toUpperCase();
    if (name.isEmpty) throw CareException('กรุณาใส่ชื่อ');
    if (!RegExp(r'^[A-Z0-9_-]{1,32}$').hasMatch(code)) {
      throw CareException('รหัสเตียงใช้ตัวอักษร ตัวเลข - หรือ _');
    }
    _ensureBedFree(code, exceptId: patientId);
    await api.saveHealth(
      patientId: patientId,
      fullName: name,
      age: age,
      bedCode: code,
      bedStatus: bedStatus.trim(),
      conditions: conditions,
      medications: medications,
      notes: notes.trim(),
      step: state.patientStep,
    );
    if (newPassword.isNotEmpty) {
      await api.setPatientPassword(patientId: patientId, password: newPassword);
    }
    final previousCode = state.bedCode;
    state.showProfile(
      patientId: patientId,
      name: name,
      age: age,
      bedStatus: bedStatus.trim(),
      conditions: conditions,
      medications: medications,
      notes: notes.trim(),
      bedCode: code,
      patientStep: state.patientStep,
      presetHead: state.presetHead,
      presetFoot: state.presetFoot,
    );
    patients = [
      for (final patient in patients)
        if (patient.id == patientId)
          PatientRecord(
            id: patient.id,
            fullName: name,
            age: age,
            bedCode: code,
            bedStatus: bedStatus.trim(),
            conditions: conditions,
            medications: medications,
            notes: notes.trim(),
            stepDegrees: patient.stepDegrees,
            presetHead: patient.presetHead,
            presetFoot: patient.presetFoot,
            dayStatus: patient.dayStatus,
            dayStatusOn: patient.dayStatusOn,
          )
        else
          patient,
    ];
    notifyListeners();
    if (code != previousCode) await link.retarget();
  }

  void _watchProfile() {
    _profileTimer ??= Timer.periodic(const Duration(seconds: 4), (_) {
      unawaited(refreshProfile());
    });
  }

  Future<void> refreshProfile() async {
    if (phase != SessionPhase.ready) return;
    try {
      if (state.caregiverMode) {
        final loaded = await api.loadPatients();
        patients = loaded;
        PatientRecord? current;
        for (final patient in loaded) {
          if (patient.id == state.patientId) current = patient;
        }
        if (current != null) _show(current);
        notifyListeners();
        return;
      }
      final patient = await api.loadOwnPatient();
      if (patient != null) _show(patient);
    } catch (_) {}
  }

  Future<void> sendEmergency() async {
    final patientId = state.patientId;
    if (patientId == null) throw CareException('ยังไม่มีข้อมูลคนไข้');
    final last = _lastEmergencyAt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 20)) {
      throw CareException('ส่งไปแล้ว รอสักครู่ก่อนส่งอีกครั้ง');
    }
    await api.logEmergency(patientId: patientId);
    _lastEmergencyAt = DateTime.now();
    await refreshHistory();
  }

  Future<List<MenuItem>> loadMenu(String patientId) {
    return api.loadMenu(patientId);
  }

  Future<void> saveMenu(List<MenuItem> items) async {
    final patientId = state.patientId;
    if (patientId == null) throw CareException('ยังไม่ได้เลือกคนไข้');
    final saved = <MenuItem>[];
    final seen = <String>{};
    for (final item in items) {
      final name = item.name.trim();
      if (name.isEmpty || !seen.add(name)) continue;
      if (name.length > 40) {
        throw CareException('ชื่อเมนูยาวเกิน 40 ตัวอักษร');
      }
      final category = switch (item.category) {
        'drink' => 'drink',
        'special' => 'special',
        _ => 'food',
      };
      saved.add(MenuItem(name: name, category: category));
    }
    try {
      await api.replaceMenu(patientId: patientId, items: saved);
    } on CareException {
      rethrow;
    } catch (_) {
      throw CareException('บันทึกเมนูไม่สำเร็จ');
    }
  }

  Future<void> sendFoodOrder(List<String> items) async {
    final patientId = state.patientId;
    if (patientId == null) throw CareException('ยังไม่มีข้อมูลคนไข้');
    if (items.isEmpty) throw CareException('เลือกอาหารก่อนสั่ง');
    await api.logFoodOrder(patientId: patientId, items: items);
    await refreshHistory();
  }

  Future<void> acknowledgeFoodOrder(String id) async {
    await api.acknowledgeEmergency(id);
    unawaited(DeviceAlerts.dismissIncoming(id));
    String? patientId;
    for (final order in openFoodOrders) {
      if (order.id == id) patientId = order.patientId;
    }
    openFoodOrders = [
      for (final order in openFoodOrders)
        if (order.id != id) order,
    ];
    notifyListeners();
    if (patientId != null && patientId == state.patientId) {
      await refreshHistory();
    }
  }

  void _watchAlerts() {
    _alertTimer ??= Timer.periodic(const Duration(seconds: 2), (_) {
      unawaited(refreshAlerts());
    });
    unawaited(refreshAlerts());
  }

  Future<void> refreshAlerts() async {
    if (phase != SessionPhase.ready) return;
    if (!state.caregiverMode) {
      await _refreshCareReplies();
      return;
    }
    try {
      final loaded = await api.loadOpenEmergencies();
      final foods = await api.loadOpenFoodOrders();
      final previous = {for (final alert in openAlerts) alert.id};
      final previousFood = {for (final order in openFoodOrders) order.id};
      final arrived = loaded.any((alert) => !previous.contains(alert.id));
      final foodArrived = foods.any((order) => !previousFood.contains(order.id));
      final same = loaded.length == openAlerts.length &&
          loaded.every((alert) => previous.contains(alert.id));
      final foodSame = foods.length == openFoodOrders.length &&
          foods.every((order) => previousFood.contains(order.id));
      if (same && foodSame && !arrived && !foodArrived) return;
      openAlerts = loaded;
      openFoodOrders = foods;
      notifyListeners();
      for (final alert in loaded) {
        if (previous.contains(alert.id)) continue;
        final name = alert.patientName.isEmpty ? 'คนไข้' : alert.patientName;
        final bed = alert.bedCode.isEmpty ? '' : ' · ${alert.bedCode}';
        unawaited(DeviceAlerts.showIncoming(
          id: alert.id,
          title: 'เหตุฉุกเฉิน',
          body: '$name ขอความช่วยเหลือ$bed',
        ));
      }
      for (final order in foods) {
        if (previousFood.contains(order.id)) continue;
        final name = order.patientName.isEmpty ? 'คนไข้' : order.patientName;
        unawaited(DeviceAlerts.showIncoming(
          id: order.id,
          title: 'ออเดอร์อาหาร',
          body: '$name สั่ง ${order.items.join(' · ')}',
        ));
      }
      final current = state.patientId;
      if ((arrived && loaded.any((alert) => alert.patientId == current)) ||
          (foodArrived && foods.any((order) => order.patientId == current))) {
        await refreshHistory();
      }
    } catch (_) {}
  }

  Future<void> _refreshCareReplies() async {
    try {
      final loaded = await api.loadCareReplies();
      final previous = {for (final reply in careReplies) reply.id};
      final same = loaded.length == careReplies.length &&
          loaded.every((reply) => previous.contains(reply.id));
      if (same) return;
      careReplies = loaded;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> markCareReplySeen(String id) async {
    await api.markCareReplySeen(id);
    careReplies = [
      for (final reply in careReplies)
        if (reply.id != id) reply,
    ];
    notifyListeners();
    await refreshHistory();
  }

  Future<void> acknowledgeEmergency(String id) async {
    await api.acknowledgeEmergency(id);
    unawaited(DeviceAlerts.dismissIncoming(id));
    String? patientId;
    for (final alert in openAlerts) {
      if (alert.id == id) patientId = alert.patientId;
    }
    openAlerts = [
      for (final alert in openAlerts)
        if (alert.id != id) alert,
    ];
    notifyListeners();
    if (patientId != null && patientId == state.patientId) {
      await refreshHistory();
    }
  }

  void _watchReminders() {
    _reminderTimer ??= Timer.periodic(const Duration(seconds: 20), (_) {
      unawaited(refreshReminders());
    });
    unawaited(refreshReminders());
  }

  Future<void> refreshReminders() async {
    if (phase != SessionPhase.ready) return;
    if (state.caregiverMode) {
      await _refreshTurn();
      await _refreshCareTasks();
      await _refreshMedicine();
      return;
    }
    await _refreshMedicine();
  }

  Future<void> _refreshMedicine() async {
    final patientId = state.patientId;
    if (patientId == null) return;
    try {
      final loaded = await api.loadDueMedicines(patientId);
      final previous = {for (final dose in dueMedicines) dose.scheduleId};
      final same = loaded.length == dueMedicines.length &&
          loaded.every((dose) => previous.contains(dose.scheduleId));
      if (same) return;
      dueMedicines = loaded;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _refreshTurn() async {
    final patientId = state.patientId;
    if (patientId == null) {
      if (!turnDue) return;
      turnDue = false;
      notifyListeners();
      return;
    }
    try {
      final tasks = await api.loadCareTasks(patientId);
      final scheduledTurn = tasks.any((task) => task.kind == CareTaskKind.turn);
      final last = await api.loadLastTurned(patientId);
      if (last == null) {
        await api.markTurned(patientId, record: false);
        lastTurnedAt = DateTime.now();
        if (turnDue) {
          turnDue = false;
          notifyListeners();
        } else {
          notifyListeners();
        }
        return;
      }
      final lastChanged = lastTurnedAt != last;
      lastTurnedAt = last;
      if (scheduledTurn) {
        if (!turnDue && !lastChanged) return;
        turnDue = false;
        notifyListeners();
        return;
      }
      final due = DateTime.now().difference(last) >= const Duration(hours: 2);
      if (due == turnDue && !lastChanged) return;
      turnDue = due;
      notifyListeners();
    } catch (_) {}
  }

  Future<List<MedicineTime>> loadMedicineTimes(String patientId) {
    return api.loadMedicineTimes(patientId);
  }

  Future<void> saveMedicineTimes(List<MedicineTime> times) async {
    final patientId = state.patientId;
    if (patientId == null) throw CareException('ยังไม่ได้เลือกคนไข้');
    try {
      await api.replaceMedicineTimes(patientId: patientId, times: times);
      unawaited(DeviceAlerts.sync(
        api,
        caregiver: state.caregiverMode,
        patientId: state.patientId,
      ));
    } on CareException {
      rethrow;
    } catch (_) {
      throw CareException('บันทึกเวลากินยาไม่สำเร็จ');
    }
  }

  Future<void> acknowledgeMedicine(DueMedicine dose) async {
    final patientId = state.patientId;
    if (patientId == null) throw CareException('ยังไม่มีข้อมูลคนไข้');
    await api.acknowledgeMedicine(patientId: patientId, dose: dose);
    dueMedicines = [
      for (final item in dueMedicines)
        if (item.scheduleId != dose.scheduleId) item,
    ];
    notifyListeners();
    await refreshHistory();
  }

  Future<List<CareTask>> loadCareTasks(String patientId) {
    return api.loadCareTasks(patientId);
  }

  Future<void> saveCareTasks(List<CareTask> tasks) async {
    final patientId = state.patientId;
    if (patientId == null) throw CareException('ยังไม่ได้เลือกคนไข้');
    try {
      await api.replaceCareTasks(patientId: patientId, tasks: tasks);
      unawaited(DeviceAlerts.sync(
        api,
        caregiver: state.caregiverMode,
        patientId: state.patientId,
      ));
      await _refreshCareTasks();
      await _refreshTurn();
    } on CareException {
      rethrow;
    } catch (_) {
      throw CareException('บันทึกตารางดูแลไม่สำเร็จ');
    }
  }

  Future<void> _refreshCareTasks() async {
    final patientId = state.patientId;
    if (patientId == null) {
      if (dueCareTasks.isEmpty) return;
      dueCareTasks = [];
      notifyListeners();
      return;
    }
    try {
      final loaded = await api.loadDueCareTasks(patientId);
      final previous = {for (final due in dueCareTasks) due.task.id};
      final same = loaded.length == dueCareTasks.length &&
          loaded.every((due) => previous.contains(due.task.id));
      if (same) return;
      dueCareTasks = loaded;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> acknowledgeCareTask(DueCareTask due) async {
    final patientId = state.patientId;
    if (patientId == null) throw CareException('ยังไม่มีข้อมูลคนไข้');
    await api.acknowledgeCareTask(patientId: patientId, due: due);
    dueCareTasks = [
      for (final item in dueCareTasks)
        if (item.task.id != due.task.id) item,
    ];
    if (due.task.kind == CareTaskKind.turn) turnDue = false;
    notifyListeners();
    unawaited(DeviceAlerts.sync(
      api,
      caregiver: state.caregiverMode,
      patientId: state.patientId,
    ));
    await refreshHistory();
  }

  Future<void> acknowledgeTurn(String patientId) async {
    await api.markTurned(patientId, record: true);
    unawaited(DeviceAlerts.sync(
      api,
      caregiver: state.caregiverMode,
      patientId: state.patientId,
    ));
    if (state.patientId == patientId) {
      turnDue = false;
      notifyListeners();
      await refreshHistory();
    }
  }

  Future<void> savePreset({required int head, required int foot}) async {
    final patientId = state.patientId;
    if (patientId == null) throw CareException('ยังไม่ได้เลือกคนไข้');
    final nextHead = head.clamp(0, AppState.headMax);
    final nextFoot = foot.clamp(0, AppState.footMax);
    await api.savePreset(
      patientId: patientId,
      head: nextHead,
      foot: nextFoot,
    );
    state.setPresetAngles(head: nextHead, foot: nextFoot);
    patients = [
      for (final patient in patients)
        if (patient.id == patientId)
          PatientRecord(
            id: patient.id,
            fullName: patient.fullName,
            age: patient.age,
            bedCode: patient.bedCode,
            bedStatus: patient.bedStatus,
            conditions: patient.conditions,
            medications: patient.medications,
            notes: patient.notes,
            stepDegrees: patient.stepDegrees,
            presetHead: nextHead,
            presetFoot: nextFoot,
            dayStatus: patient.dayStatus,
            dayStatusOn: patient.dayStatusOn,
          )
        else
          patient,
    ];
    notifyListeners();
  }

  Future<void> refreshHistory() async {
    final patientId = state.patientId;
    final serial = ++_historySerial;
    if (patientId == null) {
      state.replaceHistory([]);
      return;
    }
    try {
      final entries = await api.loadHistory(patientId);
      if (serial != _historySerial || state.patientId != patientId) return;
      state.replaceHistory(entries);
    } catch (_) {}
  }

  Future<void> whenReady() {
    if (phase == SessionPhase.ready) return Future<void>.value();
    final done = Completer<void>();
    void listener() {
      if (phase != SessionPhase.ready) return;
      removeListener(listener);
      if (!done.isCompleted) done.complete();
    }

    addListener(listener);
    return done.future;
  }

  Future<void> signOut() async {
    try {
      await DeviceAlerts.clear(api);
    } catch (_) {}
    await api.signOut();
  }

  Future<void> _apply(Session? session) async {
    final serial = ++_loadSerial;
    if (session == null) {
      await link.stop();
      if (serial != _loadSerial) return;
      state.clearSession();
      patients = [];
      email = '';
      accountName = '';
      phase = SessionPhase.signedOut;
      openAlerts = [];
      openFoodOrders = [];
      careReplies = [];
      dueMedicines = [];
      dueCareTasks = [];
      turnDue = false;
      lastTurnedAt = null;
      dayStatus = null;
      dayStatusOn = null;
      _lastEmergencyAt = null;
      _profileTimer?.cancel();
      _profileTimer = null;
      _alertTimer?.cancel();
      _alertTimer = null;
      _reminderTimer?.cancel();
      _reminderTimer = null;
      notifyListeners();
      return;
    }
    try {
      final account = await api.loadAccount();
      if (serial != _loadSerial) return;
      email = account.email;
      accountName = account.fullName;
      state.caregiverMode = account.role == 'caregiver';
      state.setDisplaySize(
        state.caregiverMode ? DisplaySize.normal : account.displaySize,
      );
      state.setButtonSound(state.caregiverMode || account.buttonSound);
      state.setButtonSoundLevel(
        state.caregiverMode ? ButtonSoundLevel.normal : account.buttonSoundLevel,
      );
      if (state.caregiverMode) {
        state.setStepDegrees(account.controlStep);
        await _loadCaregiver();
      } else {
        final patient = await api.loadOwnPatient();
        if (serial != _loadSerial) return;
        if (patient == null) throw CareException('ยังไม่มีข้อมูลคนไข้');
        patients = [patient];
        await selectPatient(patient);
      }
      if (serial != _loadSerial) return;
      phase = SessionPhase.ready;
      error = null;
      _watchProfile();
      _watchAlerts();
      _watchReminders();
      unawaited(DeviceAlerts.register(api));
      unawaited(DeviceAlerts.sync(
        api,
        caregiver: state.caregiverMode,
        patientId: state.patientId,
      ));
    } catch (error) {
      if (serial != _loadSerial) return;
      this.error = error is CareException ? error.message : 'โหลดข้อมูลไม่สำเร็จ';
      phase = SessionPhase.ready;
    }
    notifyListeners();
  }

  Future<void> _loadCaregiver({
    bool selectFirstNew = false,
    String preferredName = '',
  }) async {
    patients = await api.loadPatients();
    if (patients.isEmpty) {
      await link.stop();
      state.patientId = null;
      state.profileName = '';
      state.bedCode = '';
      state.replaceHistory([]);
      notifyListeners();
      return;
    }
    PatientRecord? match(bool Function(PatientRecord patient) test) {
      for (final patient in patients) {
        if (test(patient)) return patient;
      }
      return null;
    }

    final preferred = match((patient) => patient.fullName == preferredName);
    final current = match((patient) => patient.id == state.patientId);
    await selectPatient(preferred ?? current ?? patients.first);
    if (selectFirstNew) notifyListeners();
  }

  void _show(PatientRecord patient) {
    state.showProfile(
      patientId: patient.id,
      name: patient.fullName,
      age: patient.age,
      bedStatus: patient.bedStatus,
      conditions: patient.conditions,
      medications: patient.medications,
      notes: patient.notes,
      bedCode: patient.bedCode,
      patientStep: patient.stepDegrees,
      presetHead: patient.presetHead,
      presetFoot: patient.presetFoot,
    );
    dayStatus = patient.dayStatus;
    dayStatusOn = patient.dayStatusOn;
  }

  Future<void> saveDayStatus(String status) async {
    final patientId = state.patientId;
    if (patientId == null) throw CareException('ยังไม่ได้เลือกคนไข้');
    final now = DateTime.now();
    final dueOn =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    await api.saveDayStatus(patientId: patientId, status: status, dueOn: dueOn);
    dayStatus = status;
    dayStatusOn = dueOn;
    patients = [
      for (final patient in patients)
        if (patient.id == patientId)
          PatientRecord(
            id: patient.id,
            fullName: patient.fullName,
            age: patient.age,
            bedCode: patient.bedCode,
            bedStatus: patient.bedStatus,
            conditions: patient.conditions,
            medications: patient.medications,
            notes: patient.notes,
            stepDegrees: patient.stepDegrees,
            presetHead: patient.presetHead,
            presetFoot: patient.presetFoot,
            dayStatus: status,
            dayStatusOn: dueOn,
          )
        else
          patient,
    ];
    notifyListeners();
  }

  Future<void> setPatientPassword(String password) async {
    final patientId = state.patientId;
    if (patientId == null) throw CareException('ยังไม่ได้เลือกคนไข้');
    await api.setPatientPassword(patientId: patientId, password: password);
  }

  @override
  void dispose() {
    _profileTimer?.cancel();
    _alertTimer?.cancel();
    _reminderTimer?.cancel();
    _auth?.cancel();
    super.dispose();
  }
}

class SessionScope extends InheritedNotifier<SessionController> {
  const SessionScope({
    super.key,
    required SessionController session,
    required super.child,
  }) : super(notifier: session);

  static SessionController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<SessionScope>();
    assert(scope != null, 'SessionScope is missing above this widget');
    return scope!.notifier!;
  }
}
