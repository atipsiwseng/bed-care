import 'package:flutter/foundation.dart';

enum HistoryKind { bed, food, drink, emergency, medicine, turn, care }

enum DisplaySize {
  normal,
  large,
  xlarge;

  /// ใหญ่เท่ากับตัวอักษรขนาด xxxLarge ของ iOS ประมาณ 1.3 เท่า
  /// ใหญ่มากอยู่ที่ 1.5 เท่า ซึ่งเป็นขั้นที่แอปผู้สูงอายุใช้ก่อนจะถึง 200% ตาม WCAG
  double get textScale => switch (this) {
        DisplaySize.normal => 1,
        DisplaySize.large => 1.3,
        DisplaySize.xlarge => 1.5,
      };

  String get storageValue => switch (this) {
        DisplaySize.normal => 'normal',
        DisplaySize.large => 'large',
        DisplaySize.xlarge => 'xlarge',
      };

  static DisplaySize parse(String? value) => switch (value) {
        'large' => DisplaySize.large,
        'xlarge' => DisplaySize.xlarge,
        _ => DisplaySize.normal,
      };
}

enum ButtonSoundLevel {
  low,
  normal,
  high;

  double get gain => switch (this) {
        ButtonSoundLevel.low => 0.35,
        ButtonSoundLevel.normal => 0.7,
        ButtonSoundLevel.high => 1,
      };

  String get storageValue => name;

  static ButtonSoundLevel parse(String? value) => switch (value) {
        'low' => ButtonSoundLevel.low,
        'high' => ButtonSoundLevel.high,
        _ => ButtonSoundLevel.normal,
      };
}

enum HistoryFilter { all, food, emergency }

class HistoryEntry {
  const HistoryEntry({
    required this.kind,
    required this.title,
    required this.timeLabel,
    this.status,
  });

  final HistoryKind kind;
  final String title;
  final String timeLabel;
  final String? status;
}

enum LinkPhase { connecting, ready, failed }

class AppState extends ChangeNotifier {
  AppState() : _history = [];

  static const headMax = 75;
  static const footMax = 45;

  static bool isValidStep(int value) => value >= 1 && value <= 10;

  int headAngle = 0;
  int footAngle = 0;
  int _stepDegrees = 5;
  int patientStep = 5;
  int presetHead = 30;
  int presetFoot = 0;
  DisplaySize displaySize = DisplaySize.normal;
  bool buttonSound = true;
  ButtonSoundLevel buttonSoundLevel = ButtonSoundLevel.normal;
  String bedCode = '';
  bool caregiverMode = false;
  String? patientId;
  String profileName = '';
  int? profileAge;
  String bedStatus = '';
  List<String> conditions = [];
  List<String> medications = [];
  String medicalNotes = '';
  DateTime? boardLastSeen;
  LinkPhase linkPhase = LinkPhase.connecting;
  DateTime _clock = DateTime.now();

  /// Called after a local button changes the angles, so the bed link can publish.
  void Function(int head, int foot)? onLocalAngles;

  /// Called after a local bed action is recorded, so it can be stored.
  void Function(String title)? onBedRecorded;

  final List<HistoryEntry> _history;

  bool get boardOnline {
    final seen = boardLastSeen;
    if (linkPhase != LinkPhase.ready || seen == null) return false;
    final age = _clock.difference(seen);
    return age >= const Duration(seconds: -5) &&
        age < const Duration(seconds: 20);
  }

  String get linkLabel {
    if (linkPhase == LinkPhase.failed) return 'เชื่อมต่อไม่สำเร็จ';
    if (linkPhase == LinkPhase.connecting) return 'กำลังเชื่อมต่อ';
    if (boardOnline) return 'บอร์ดออนไลน์';
    return 'บอร์ดยังไม่ออนไลน์';
  }

  int get stepDegrees => _stepDegrees;

  int get storedPatientStep => caregiverMode ? patientStep : _stepDegrees;

  List<HistoryEntry> get history => List.unmodifiable(_history);

  List<HistoryEntry> historyFor(HistoryFilter filter) {
    return switch (filter) {
      HistoryFilter.all => history,
      HistoryFilter.food => _history
          .where(
            (entry) =>
                entry.kind == HistoryKind.food ||
                entry.kind == HistoryKind.drink,
          )
          .toList(growable: false),
      HistoryFilter.emergency => _history
          .where((entry) => entry.kind == HistoryKind.emergency)
          .toList(growable: false),
    };
  }

  void setStepDegrees(int value) {
    if (!isValidStep(value)) {
      throw ArgumentError.value(value, 'value', 'step must be from 1 to 10');
    }
    if (value == _stepDegrees) return;
    _stepDegrees = value;
    notifyListeners();
  }

  void setPatientStep(int value) {
    if (!isValidStep(value)) {
      throw ArgumentError.value(value, 'value', 'step must be from 1 to 10');
    }
    if (value == patientStep) return;
    patientStep = value;
    notifyListeners();
  }

  void showProfile({
    required String patientId,
    required String name,
    required int? age,
    required String bedStatus,
    required List<String> conditions,
    required List<String> medications,
    required String notes,
    required String bedCode,
    required int patientStep,
    int presetHead = 30,
    int presetFoot = 0,
  }) {
    final switched = this.patientId != patientId;
    this.patientId = patientId;
    if (switched) _history.clear();
    profileName = name;
    profileAge = age;
    this.bedStatus = bedStatus;
    this.conditions = List.of(conditions);
    this.medications = List.of(medications);
    medicalNotes = notes;
    this.bedCode = bedCode;
    this.patientStep = patientStep;
    this.presetHead = presetHead.clamp(0, headMax);
    this.presetFoot = presetFoot.clamp(0, footMax);
    if (!caregiverMode) _stepDegrees = patientStep;
    notifyListeners();
  }

  void clearSession() {
    caregiverMode = false;
    patientId = null;
    profileName = '';
    profileAge = null;
    bedStatus = '';
    conditions = [];
    medications = [];
    medicalNotes = '';
    bedCode = '';
    headAngle = 0;
    footAngle = 0;
    patientStep = 5;
    presetHead = 30;
    presetFoot = 0;
    displaySize = DisplaySize.normal;
    buttonSound = true;
    buttonSoundLevel = ButtonSoundLevel.normal;
    _stepDegrees = 5;
    boardLastSeen = null;
    linkPhase = LinkPhase.connecting;
    _history.clear();
    notifyListeners();
  }

  void replaceHistory(List<HistoryEntry> entries) {
    _history
      ..clear()
      ..addAll(entries);
    notifyListeners();
  }

  void applyRemote({
    required int head,
    required int foot,
    required int step,
    DateTime? lastSeen,
  }) {
    final nextHead = head.clamp(0, headMax).toInt();
    final nextFoot = foot.clamp(0, footMax).toInt();
    final stepIsValid = isValidStep(step);
    final patientStepChanged =
        caregiverMode && stepIsValid && step != patientStep;
    if (patientStepChanged) patientStep = step;
    final nextStep = caregiverMode
        ? _stepDegrees
        : (stepIsValid ? step : _stepDegrees);
    final anglesChanged = nextHead != headAngle || nextFoot != footAngle;
    final stepChanged = nextStep != _stepDegrees;
    final seenChanged = lastSeen != null && lastSeen != boardLastSeen;
    if (!anglesChanged &&
        !stepChanged &&
        !seenChanged &&
        !patientStepChanged) {
      if (linkPhase != LinkPhase.ready) {
        linkPhase = LinkPhase.ready;
        notifyListeners();
      }
      return;
    }

    final previousHead = headAngle;
    final previousFoot = footAngle;
    headAngle = nextHead;
    footAngle = nextFoot;
    _stepDegrees = nextStep;
    if (lastSeen != null) boardLastSeen = lastSeen;
    linkPhase = LinkPhase.ready;
    if (anglesChanged) {
      _recordRemoteChange(previousHead, previousFoot);
    }
    notifyListeners();
  }

  void markLinkReady() {
    if (linkPhase == LinkPhase.ready) return;
    linkPhase = LinkPhase.ready;
    notifyListeners();
  }

  void markLinkFailed() {
    if (linkPhase == LinkPhase.failed) return;
    linkPhase = LinkPhase.failed;
    notifyListeners();
  }

  void noteClock(DateTime now) {
    final wasOnline = boardOnline;
    _clock = now;
    if (wasOnline != boardOnline) notifyListeners();
  }

  bool raiseHead() => _changeHead(_stepDegrees, 'ยกหัวเตียง');

  bool lowerHead() => _changeHead(-_stepDegrees, 'ลดหัวเตียง');

  bool raiseFoot() => _changeFoot(_stepDegrees, 'ยกขาเตียง');

  bool lowerFoot() => _changeFoot(-_stepDegrees, 'ลดขาเตียง');

  void setDisplaySize(DisplaySize size) {
    if (size == displaySize) return;
    displaySize = size;
    notifyListeners();
  }

  void setButtonSound(bool enabled) {
    if (enabled == buttonSound) return;
    buttonSound = enabled;
    notifyListeners();
  }

  void setButtonSoundLevel(ButtonSoundLevel level) {
    if (level == buttonSoundLevel) return;
    buttonSoundLevel = level;
    notifyListeners();
  }

  void setPresetAngles({required int head, required int foot}) {
    final nextHead = head.clamp(0, headMax);
    final nextFoot = foot.clamp(0, footMax);
    if (nextHead == presetHead && nextFoot == presetFoot) return;
    presetHead = nextHead;
    presetFoot = nextFoot;
    notifyListeners();
  }

  bool moveTo({required int head, required int foot}) {
    final nextHead = head.clamp(0, headMax);
    final nextFoot = foot.clamp(0, footMax);
    if (nextHead == headAngle && nextFoot == footAngle) return false;
    headAngle = nextHead;
    footAngle = nextFoot;
    _recordBed('ท่าที่ตั้งไว้');
    _emitLocal();
    return true;
  }

  bool lieFlat() {
    if (headAngle == 0 && footAngle == 0) return false;
    headAngle = 0;
    footAngle = 0;
    _recordBed('ท่านอนปกติ');
    _emitLocal();
    return true;
  }

  void _emitLocal() {
    notifyListeners();
    onLocalAngles?.call(headAngle, footAngle);
  }

  void _recordRemoteChange(int previousHead, int previousFoot) {
    if (headAngle == 0 &&
        footAngle == 0 &&
        (previousHead != 0 || previousFoot != 0)) {
      _recordBed('ท่านอนปกติ', persist: false);
      return;
    }
    if (headAngle != previousHead) {
      _recordBed(
        headAngle > previousHead ? 'ยกหัวเตียง' : 'ลดหัวเตียง',
        persist: false,
      );
    }
    if (footAngle != previousFoot) {
      _recordBed(
        footAngle > previousFoot ? 'ยกขาเตียง' : 'ลดขาเตียง',
        persist: false,
      );
    }
  }

  bool _changeHead(int delta, String action) {
    final next = (headAngle + delta).clamp(0, headMax);
    if (next == headAngle) return false;
    headAngle = next;
    _recordBed(action);
    _emitLocal();
    return true;
  }

  bool _changeFoot(int delta, String action) {
    final next = (footAngle + delta).clamp(0, footMax);
    if (next == footAngle) return false;
    footAngle = next;
    _recordBed(action);
    _emitLocal();
    return true;
  }

  void _recordBed(String action, {bool persist = true}) {
    final title = 'ปรับเตียง ($action)';
    _history.insert(
      0,
      HistoryEntry(
        kind: HistoryKind.bed,
        title: title,
        timeLabel: _todayLabel(),
      ),
    );
    if (persist) onBedRecorded?.call(title);
  }

  static String _todayLabel() {
    final now = DateTime.now();
    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');
    return 'วันนี้ $hour:$minute น.';
  }
}
