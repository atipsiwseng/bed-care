import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:bed_care/config/supabase_config.dart';
import 'package:bed_care/data/care_api.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

final _plugin = FlutterLocalNotificationsPlugin();
final _reminderIds = <int>{};
var _ready = false;

const _incomingDetails = NotificationDetails(
  android: AndroidNotificationDetails(
    'care-alerts-public',
    'เหตุจากอีกเครื่อง',
    channelDescription: 'เหตุฉุกเฉินและออเดอร์อาหาร',
    importance: Importance.max,
    priority: Priority.max,
    visibility: NotificationVisibility.public,
    ticker: 'มีการแจ้งเตือนใหม่',
    category: AndroidNotificationCategory.event,
    playSound: true,
    enableVibration: true,
  ),
);

const _watchAlarmId = 7;
const _watchKey = 'watch_closed_app';
const _shownKey = 'shown_incoming_ids_v2';
const _watchChannel = MethodChannel('bed_care/watch');

Future<void> prepareAlerts() async {
  if (!Platform.isAndroid) return;
  try {
    await AndroidAlarmManager.initialize();
  } catch (_) {}
}

Future<void> registerPush(CareApi api) async {}

Future<void> syncReminders(
  CareApi api, {
  required bool caregiver,
  required String? patientId,
}) async {
  if (!Platform.isAndroid) return;
  try {
    await _prepare();
    for (final id in _reminderIds) {
      await _plugin.cancel(id: id);
    }
    _reminderIds.clear();
    if (caregiver) {
      final tasks = await api.loadCareTaskAlarms();
      final scheduledTurns = {
        for (final alarm in tasks)
          if (alarm.task.kind == CareTaskKind.turn) alarm.patientId,
      };
      final clocks = await api.loadTurnClocks();
      await _scheduleTurns([
        for (final clock in clocks)
          if (!scheduledTurns.contains(clock.patientId)) clock,
      ]);
      await _scheduleCareTasks(tasks);
      await _scheduleCaregiverMedicines(await api.loadMedicineAlarms());
      await _startClosedWatch(api);
    } else {
      await _stopClosedWatch(api);
      if (patientId != null) {
        await _scheduleMedicines(await api.loadMedicineTimes(patientId));
      }
    }
  } catch (_) {}
}

Future<void> clearAlerts(CareApi api) async {
  if (!Platform.isAndroid) return;
  try {
    await _stopClosedWatch(api);
    await _prepare();
    await _plugin.cancelAll();
  } catch (_) {}
}

Future<void> showIncoming({
  required String id,
  required String title,
  required String body,
}) async {
  if (!Platform.isAndroid) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    final shown = prefs.getStringList(_shownKey) ?? [];
    if (shown.contains(id)) return;
    await _ensurePlugin();
    await _plugin.show(
      id: _alertId(id),
      title: title,
      body: body,
      notificationDetails: _incomingDetails,
    );
    shown.add(id);
    if (shown.length > 80) shown.removeRange(0, shown.length - 80);
    await prefs.setStringList(_shownKey, shown);
  } catch (error, stack) {
    debugPrint('showIncoming failed: $error\n$stack');
  }
}

Future<void> dismissIncoming(String id) async {
  if (!Platform.isAndroid || !_ready) return;
  try {
    await _plugin.cancel(id: _alertId(id));
  } catch (_) {}
}

int _alertId(String id) {
  var hash = 0;
  for (final unit in id.codeUnits) {
    hash = (hash * 31 + unit) & 0x3fffffff;
  }
  return 20000 + (hash % 20000);
}

Future<void> _startClosedWatch(CareApi api) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(_watchKey, true);
  var token = prefs.getString('watch_device_token');
  if (token == null || token.length < 32) {
    final bytes = List<int>.generate(32, (_) => Random.secure().nextInt(256));
    token = base64Url.encode(bytes);
    await prefs.setString('watch_device_token', token);
  }
  try {
    await api.saveWatchToken(token);
  } catch (error) {
    debugPrint('watch token save failed: $error');
  }
  try {
    await AndroidAlarmManager.cancel(_watchAlarmId);
  } catch (_) {}
  try {
    await _watchChannel.invokeMethod<void>('start', {'token': token});
  } catch (error) {
    debugPrint('care watch start failed: $error');
  }
}

Future<void> _stopClosedWatch(CareApi api) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(_watchKey, false);
  await prefs.remove('watch_device_token');
  try {
    await api.deleteWatchToken();
  } catch (_) {}
  try {
    await AndroidAlarmManager.cancel(_watchAlarmId);
  } catch (_) {}
  try {
    await _watchChannel.invokeMethod<void>('stop');
  } catch (_) {}
}

@pragma('vm:entry-point')
Future<void> watchClosedAppAlerts() async {}

@pragma('vm:entry-point')
Future<void> careWatchLoop() async {
  WidgetsFlutterBinding.ensureInitialized();
  var ready = false;
  while (await _watchEnabled()) {
    try {
      if (!ready) {
        await _ensurePlugin();
        await Supabase.initialize(
          url: SupabaseConfig.url,
          publishableKey: SupabaseConfig.publishableKey,
        );
        ready = true;
      }
      await _postOpenAlerts();
    } catch (error, stack) {
      ready = false;
      debugPrint('care watch failed: $error\n$stack');
    }
    await Future<void>.delayed(const Duration(seconds: 15));
  }
}

Future<bool> _watchEnabled() async {
  try {
    final value = await _watchChannel.invokeMethod<bool>('enabled');
    if (value != null) return value;
  } catch (_) {}
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  return prefs.getBool(_watchKey) == true;
}

Future<void> _postOpenAlerts() async {
  final client = Supabase.instance.client;
  if (client.auth.currentSession == null) {
    debugPrint('care watch: no session');
    return;
  }
  final api = CareApi(client);
  final account = await api.loadAccount();
  if (account.role != 'caregiver') return;
  for (final alert in await api.loadOpenEmergencies()) {
    final name = alert.patientName.isEmpty ? 'คนไข้' : alert.patientName;
    final bed = alert.bedCode.isEmpty ? '' : ' · ${alert.bedCode}';
    await showIncoming(
      id: alert.id,
      title: 'เหตุฉุกเฉิน',
      body: '$name ขอความช่วยเหลือ$bed',
    );
  }
  for (final order in await api.loadOpenFoodOrders()) {
    final name = order.patientName.isEmpty ? 'คนไข้' : order.patientName;
    await showIncoming(
      id: order.id,
      title: 'ออเดอร์อาหาร',
      body: '$name สั่ง ${order.items.join(' · ')}',
    );
  }
}

Future<void> _prepare() async {
  await _ensurePlugin();
  try {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
    await android?.requestExactAlarmsPermission();
  } catch (_) {}
}

Future<void> _ensurePlugin() async {
  if (_ready) return;
  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Asia/Bangkok'));
  await _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
  );
  _ready = true;
}

Future<void> _scheduleMedicines(List<MedicineTime> times) async {
  const details = NotificationDetails(
    android: AndroidNotificationDetails(
      'care-reminders',
      'แจ้งเตือนการดูแล',
      channelDescription: 'เวลากินยาและเวลาพลิกตัว',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );
  var id = 1;
  for (final time in times) {
    final when = _nextDaily(time.minuteOfDay);
    _reminderIds.add(id);
    await _plugin.zonedSchedule(
      id: id,
      title: 'ถึงเวลากินยา',
      body: time.name,
      scheduledDate: when,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
    id += 1;
  }
}

Future<void> _scheduleCaregiverMedicines(List<MedicineAlarm> alarms) async {
  const details = NotificationDetails(
    android: AndroidNotificationDetails(
      'care-reminders',
      'แจ้งเตือนการดูแล',
      channelDescription: 'เวลากินยาและเวลาพลิกตัว',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );
  var id = 5000;
  for (final alarm in alarms) {
    final when = _nextDaily(alarm.minuteOfDay);
    _reminderIds.add(id);
    await _plugin.zonedSchedule(
      id: id,
      title: 'ถึงเวลากินยา',
      body: '${alarm.patientName} · ${alarm.name}',
      scheduledDate: when,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
    id += 1;
  }
}

Future<void> _scheduleTurns(List<TurnClock> clocks) async {
  const details = NotificationDetails(
    android: AndroidNotificationDetails(
      'care-reminders',
      'แจ้งเตือนการดูแล',
      channelDescription: 'เวลากินยาและเวลาพลิกตัว',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );
  final now = tz.TZDateTime.now(tz.local);
  var id = 1000;
  for (final clock in clocks) {
    final due = clock.lastTurned?.add(const Duration(hours: 2));
    final when = due == null
        ? now.add(const Duration(hours: 2))
        : tz.TZDateTime.from(due, tz.local);
    if (!when.isAfter(now)) continue;
    _reminderIds.add(id);
    await _plugin.zonedSchedule(
      id: id,
      title: 'ถึงเวลาพลิกตัว',
      body: clock.name,
      scheduledDate: when,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
    id += 1;
  }
}

Future<void> _scheduleCareTasks(List<CareTaskAlarm> alarms) async {
  const details = NotificationDetails(
    android: AndroidNotificationDetails(
      'care-reminders',
      'แจ้งเตือนการดูแล',
      channelDescription: 'เวลากินยาและเวลาพลิกตัว',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );
  var id = 3000;
  for (final alarm in alarms) {
    final when = _nextDaily(alarm.task.minuteOfDay);
    final title = switch (alarm.task.kind) {
      CareTaskKind.meal => 'ถึงเวลากินข้าว',
      CareTaskKind.turn => 'ถึงเวลาพลิกตัว',
      CareTaskKind.other => alarm.task.title,
    };
    _reminderIds.add(id);
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: alarm.patientName,
      scheduledDate: when,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
    id += 1;
  }
}

tz.TZDateTime _nextDaily(int minuteOfDay) {
  final now = tz.TZDateTime.now(tz.local);
  final hour = minuteOfDay ~/ 60;
  final minute = minuteOfDay % 60;
  var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
  if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
  return when;
}
