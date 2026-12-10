import 'dart:js_interop';

import 'package:bed_care/data/care_api.dart';
import 'package:bed_care/notifications/vapid_public.dart';

@JS('bedCareEnablePush')
external JSPromise<JSObject?> _enablePush(JSString publicKey);

Future<void> prepareAlerts() async {}

Future<void> registerPush(CareApi api) async {
  try {
    final result = await _enablePush(vapidPublicKey.toJS).toDart;
    if (result == null) return;
    final value = result.dartify();
    if (value is! Map) return;
    final endpoint = value['endpoint'];
    final p256dh = value['p256dh'];
    final auth = value['auth'];
    if (endpoint is! String || p256dh is! String || auth is! String) return;
    await api.savePushSubscription(
      endpoint: endpoint,
      p256dh: p256dh,
      authKey: auth,
    );
  } catch (_) {}
}

Future<void> syncReminders(
  CareApi api, {
  required bool caregiver,
  required String? patientId,
}) async {}

Future<void> clearAlerts(CareApi api) async {
  try {
    await api.deletePushSubscriptions();
  } catch (_) {}
}

Future<void> showIncoming({
  required String id,
  required String title,
  required String body,
}) async {}

Future<void> dismissIncoming(String id) async {}

Future<void> careWatchLoop() async {}
