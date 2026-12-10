import 'device_alerts_web.dart'
    if (dart.library.io) 'device_alerts_io.dart' as impl;

import 'package:bed_care/data/care_api.dart';

abstract final class DeviceAlerts {
  static Future<void> prepare() => impl.prepareAlerts();

  static Future<void> register(CareApi api) => impl.registerPush(api);

  static Future<void> sync(
    CareApi api, {
    required bool caregiver,
    required String? patientId,
  }) {
    return impl.syncReminders(api, caregiver: caregiver, patientId: patientId);
  }

  static Future<void> clear(CareApi api) => impl.clearAlerts(api);

  static Future<void> showIncoming({
    required String id,
    required String title,
    required String body,
  }) {
    return impl.showIncoming(id: id, title: title, body: body);
  }

  static Future<void> dismissIncoming(String id) => impl.dismissIncoming(id);

  static Future<void> watchLoop() => impl.careWatchLoop();
}
