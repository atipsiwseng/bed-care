import 'dart:async';

import 'package:bed_care/state/app_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BedLink {
  BedLink(this.state);

  final AppState state;
  RealtimeChannel? _channel;
  Timer? _clock;
  Timer? _poll;
  Timer? _reconnect;
  Timer? _releaseHold;
  bool _closed = false;
  bool _pushing = false;
  int? _pendingHead;
  int? _pendingFoot;
  int _hold = 0;
  int _fetchSerial = 0;
  int _channelSerial = 0;

  Future<void> start() async {
    if (!_closed && _poll != null) {
      await retarget();
      return;
    }
    _closed = false;
    state.onLocalAngles = (head, foot) {
      _hold++;
      _releaseHold?.cancel();
      _pushAngles(head, foot);
    };
    _clock ??= Timer.periodic(const Duration(seconds: 2), (_) {
      state.noteClock(DateTime.now());
    });
    await _fetch(insertIfMissing: true);
    _listen();
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => _fetch());
  }

  Future<void> retarget() async {
    _hold = 0;
    _pendingHead = null;
    _pendingFoot = null;
    _reconnect?.cancel();
    _reconnect = null;
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      await Supabase.instance.client.removeChannel(channel);
    }
    if (_closed || state.bedCode.isEmpty) return;
    _listen();
    await _fetch();
  }

  Future<void> stop() async {
    _closed = true;
    _clock?.cancel();
    _poll?.cancel();
    _reconnect?.cancel();
    _releaseHold?.cancel();
    _clock = null;
    _poll = null;
    _reconnect = null;
    _releaseHold = null;
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      await Supabase.instance.client.removeChannel(channel);
    }
  }

  void _listen() {
    if (_closed || state.bedCode.isEmpty) return;
    final topic = 'bed_state_${state.bedCode}_${_channelSerial++}';
    final channel = Supabase.instance.client
        .channel(topic)
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'bed_state',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'bed_code',
            value: state.bedCode,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            if (record.isEmpty) return;
            _applyRow(record);
          },
        );
    _channel = channel;
    channel.subscribe((status, _) {
      if (_closed || !identical(_channel, channel)) return;
      if (status == RealtimeSubscribeStatus.subscribed) {
        state.markLinkReady();
        return;
      }
      if (status == RealtimeSubscribeStatus.channelError ||
          status == RealtimeSubscribeStatus.timedOut ||
          status == RealtimeSubscribeStatus.closed) {
        _scheduleReconnect();
      }
    });
  }

  void _scheduleReconnect() {
    if (_closed || _reconnect != null) return;
    _reconnect = Timer(const Duration(seconds: 2), () {
      _reconnect = null;
      if (_closed) return;
      _listen();
      _fetch();
    });
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      Supabase.instance.client.removeChannel(channel);
    }
  }

  Future<void> _fetch({bool insertIfMissing = false}) async {
    if (state.bedCode.isEmpty) return;
    final serial = ++_fetchSerial;
    final client = Supabase.instance.client;
    try {
      final rows = await client
          .from('bed_state')
          .select('head_angle, foot_angle, step_degrees, last_seen')
          .eq('bed_code', state.bedCode);
      if (_closed || serial != _fetchSerial) return;
      if (rows.isEmpty) {
        if (!insertIfMissing) return;
        await client.from('bed_state').insert({
          'bed_code': state.bedCode,
          'head_angle': state.headAngle,
          'foot_angle': state.footAngle,
          'step_degrees': state.storedPatientStep,
        });
      } else {
        _applyRow(rows.first);
      }
      state.markLinkReady();
    } catch (_) {
      if (!_closed) state.markLinkFailed();
    }
  }

  void _applyRow(Map<String, dynamic> row) {
    final head = _asInt(row['head_angle']);
    final foot = _asInt(row['foot_angle']);
    final step = _asInt(row['step_degrees']);
    if (head == null || foot == null) return;
    final keepLocal =
        _hold > 0 && (head != state.headAngle || foot != state.footAngle);
    if (!keepLocal) _hold = 0;
    state.applyRemote(
      head: keepLocal ? state.headAngle : head,
      foot: keepLocal ? state.footAngle : foot,
      step: step ?? state.stepDegrees,
      lastSeen: _parseTime(row['last_seen']),
    );
  }

  Future<void> _pushAngles(int head, int foot) async {
    _pendingHead = head;
    _pendingFoot = foot;
    if (_pushing) return;
    _pushing = true;
    try {
      while (_pendingHead != null && _pendingFoot != null) {
        final nextHead = _pendingHead!;
        final nextFoot = _pendingFoot!;
        _pendingHead = null;
        _pendingFoot = null;
        try {
          await Supabase.instance.client
              .from('bed_state')
              .update({'head_angle': nextHead, 'foot_angle': nextFoot})
              .eq('bed_code', state.bedCode);
          if (_closed) return;
          state.markLinkReady();
          _releaseHold?.cancel();
          _releaseHold = Timer(const Duration(milliseconds: 1200), () {
            _hold = 0;
          });
        } catch (_) {
          _hold = 0;
          if (!_closed) state.markLinkFailed();
        }
      }
    } finally {
      _pushing = false;
    }
  }

  int? _asInt(Object? value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  DateTime? _parseTime(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  void dispose() {
    _closed = true;
    _clock?.cancel();
    _poll?.cancel();
    _reconnect?.cancel();
    _releaseHold?.cancel();
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      Supabase.instance.client.removeChannel(channel);
    }
  }
}
