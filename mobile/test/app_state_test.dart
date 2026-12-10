import 'dart:convert';

import 'package:bed_care/content/bed_hour_slots.dart';
import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/notifications/vapid_public.dart';
import 'package:bed_care/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('care task titles stay short for the caregiver schedule', () {
    expect(
      const CareTask(kind: CareTaskKind.meal, minuteOfDay: 7 * 60).title,
      'กินข้าว',
    );
    expect(
      const CareTask(kind: CareTaskKind.turn, minuteOfDay: 10 * 60).title,
      'พลิกตัว',
    );
    expect(
      const CareTask(
        kind: CareTaskKind.other,
        minuteOfDay: 14 * 60 + 30,
        label: ' อาบน้ำ ',
      ).title,
      'อาบน้ำ',
    );
  });

  test('head angle follows the step and stops at 75', () {
    final state = AppState();
    expect(state.stepDegrees, 5);
    expect(state.raiseHead(), isTrue);
    expect(state.headAngle, 5);

    state.setStepDegrees(10);
    expect(state.raiseHead(), isTrue);
    expect(state.headAngle, 15);

    for (var i = 0; i < 20; i++) {
      state.raiseHead();
    }
    expect(state.headAngle, 75);
    expect(state.raiseHead(), isFalse);
  });

  test('foot angle stops at 45 and flat resets both axes', () {
    final state = AppState();
    state.setStepDegrees(10);
    expect(state.raiseFoot(), isTrue);
    expect(state.raiseFoot(), isTrue);
    expect(state.raiseFoot(), isTrue);
    expect(state.raiseFoot(), isTrue);
    expect(state.raiseFoot(), isTrue);
    expect(state.raiseFoot(), isFalse);
    expect(state.footAngle, 45);

    state.raiseHead();
    expect(state.lieFlat(), isTrue);
    expect(state.headAngle, 0);
    expect(state.footAngle, 0);
    expect(state.lieFlat(), isFalse);
  });

  test('step is any whole degree from 1 to 10', () {
    final state = AppState();
    state.setStepDegrees(2);
    expect(state.stepDegrees, 2);
    expect(state.raiseHead(), isTrue);
    expect(state.headAngle, 2);
    expect(() => state.setStepDegrees(0), throwsArgumentError);
    expect(() => state.setStepDegrees(11), throwsArgumentError);
  });

  test('a bed change is added to history and food filter hides it', () {
    final state = AppState();
    final before = state.history.length;
    state.raiseHead();
    expect(state.history.first.title, 'ปรับเตียง (ยกหัวเตียง)');
    expect(state.history.length, before + 1);
    expect(
      state.historyFor(HistoryFilter.food).every(
        (entry) =>
            entry.kind == HistoryKind.food || entry.kind == HistoryKind.drink,
      ),
      isTrue,
    );
  });

  test('a remote bed update is shown and is not published again', () {
    final state = AppState();
    final pushed = <int>[];
    state.onLocalAngles = (head, foot) => pushed.add(head + foot);
    final seen = DateTime.utc(2026, 10, 25, 14);

    state.noteClock(seen.subtract(const Duration(hours: 1)));
    state.applyRemote(head: 10, foot: 5, step: 5, lastSeen: seen);

    expect(state.headAngle, 10);
    expect(state.footAngle, 5);
    expect(state.boardOnline, isFalse);
    state.noteClock(seen.add(const Duration(seconds: 3)));
    expect(state.boardOnline, isTrue);
    expect(pushed, isEmpty);
    expect(state.history[0].title, 'ปรับเตียง (ยกขาเตียง)');
    expect(state.history[1].title, 'ปรับเตียง (ยกหัวเตียง)');

    final count = state.history.length;
    state.applyRemote(
      head: 10,
      foot: 5,
      step: 5,
      lastSeen: seen.add(const Duration(seconds: 4)),
    );
    expect(state.history.length, count);
    expect(pushed, isEmpty);
  });

  test('switching the open patient drops the other patient history', () {
    final state = AppState();
    state.showProfile(
      patientId: 'a',
      name: 'หนึ่ง',
      age: 20,
      bedStatus: '',
      conditions: const [],
      medications: const [],
      notes: '',
      bedCode: 'BED-001',
      patientStep: 5,
    );
    state.raiseHead();
    expect(state.history, isNotEmpty);

    state.showProfile(
      patientId: 'a',
      name: 'หนึ่ง',
      age: 20,
      bedStatus: '',
      conditions: const [],
      medications: const [],
      notes: '',
      bedCode: 'BED-001',
      patientStep: 5,
    );
    expect(state.history, isNotEmpty);

    state.showProfile(
      patientId: 'b',
      name: 'สอง',
      age: 30,
      bedStatus: '',
      conditions: const [],
      medications: const [],
      notes: '',
      bedCode: 'BED-002',
      patientStep: 5,
    );
    expect(state.profileName, 'สอง');
    expect(state.history, isEmpty);
  });

  test('a saved posture moves both axes to that angle', () {
    final state = AppState();
    state.raiseHead();
    state.raiseFoot();
    expect(state.moveTo(head: 30, foot: 0), isTrue);
    expect(state.headAngle, 30);
    expect(state.footAngle, 0);
    expect(state.history.first.title, 'ปรับเตียง (ท่าที่ตั้งไว้)');
    expect(state.moveTo(head: 30, foot: 0), isFalse);
    expect(DisplaySize.normal.textScale, 1);
    expect(DisplaySize.large.textScale, 1.3);
    expect(DisplaySize.xlarge.textScale, 1.5);
    expect(DisplaySize.parse('xlarge'), DisplaySize.xlarge);
    expect(DisplaySize.parse('other'), DisplaySize.normal);
    expect(ButtonSoundLevel.low.gain, 0.35);
    expect(ButtonSoundLevel.normal.gain, 0.7);
    expect(ButtonSoundLevel.high.gain, 1);
    expect(ButtonSoundLevel.parse('high'), ButtonSoundLevel.high);
    expect(ButtonSoundLevel.parse('other'), ButtonSoundLevel.normal);
    state.setButtonSound(false);
    state.setButtonSoundLevel(ButtonSoundLevel.high);
    state.clearSession();
    expect(state.buttonSound, isTrue);
    expect(state.buttonSoundLevel, ButtonSoundLevel.normal);
    expect(state.moveTo(head: 95, foot: -4), isTrue);
    expect(state.headAngle, 75);
    expect(state.footAngle, 0);
  });

  test('bed hour labels use the Thai 3 hour ranges', () {
    expect(BedHourSlots.labels, [
      'เที่ยงคืน-ตี3',
      'ตี3-6โมงเช้า',
      '6โมงเช้า-9โมง',
      '9โมง-เที่ยง',
      'เที่ยง-บ่าย3',
      'บ่าย3-6โมงเย็น',
      '6โมงเย็น-3ทุ่ม',
      '3ทุ่ม-เที่ยงคืน',
    ]);
    expect(BedHourSlots.labelFor(4), 'เที่ยง-บ่าย3');
    expect(BedHourSlots.labelFor(7), '3ทุ่ม-เที่ยงคืน');
    expect(BedHourSlots.labelFor(-1), isNull);
    expect(BedHourSlots.labelFor(8), isNull);
  });

  test('browser push key is an uncompressed P-256 point', () {
    final padded = vapidPublicKey.padRight(
      vapidPublicKey.length + (4 - vapidPublicKey.length % 4) % 4,
      '=',
    );
    final bytes = base64Url.decode(padded);
    expect(bytes.length, 65);
    expect(bytes.first, 4);
  });
}
