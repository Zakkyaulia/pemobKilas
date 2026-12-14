import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../main.dart';
import '../models/draft_model.dart';
import 'draft_repository.dart';

typedef DraftReminderScheduleFn = Future<void> Function({
  required int id,
  required String title,
  required String body,
  required Duration delay,
  Map<String, dynamic>? data,
});

typedef DraftReminderCancelFn = Future<void> Function(int id);

typedef DraftReminderDemoFn = Future<bool> Function({
  required int id,
  required String title,
  required String body,
  required Duration delay,
});

/// Layanan pengingat lokal terjadwal untuk draft yang belum terunggah (FR-C6).
///
/// - Memantau perubahan daftar draft di [DraftRepository]
/// - Menjadwalkan notifikasi lokal apabila masih ada draft berstatus
///   [DraftStatus.menunggu] atau [DraftStatus.gagal]
/// - Membatalkan pengingat otomatis saat seluruh draft terunggah/dihapus
///   atau ketika pengguna logout
/// - Menyimpan preferensi aktif/nonaktif pengingat draft di [SharedPreferences]
class DraftReminderService extends ChangeNotifier {
  DraftReminderService._({
    DraftRepository? draftRepository,
    DraftReminderScheduleFn? scheduleFn,
    DraftReminderCancelFn? cancelFn,
    DraftReminderDemoFn? demoTriggerFn,
    Duration? reminderDelay,
  }) : _draftRepo = draftRepository ?? DraftRepository.instance,
       _scheduleFn = scheduleFn ?? _defaultSchedule,
       _cancelFn = cancelFn ?? _defaultCancel,
       _demoTriggerFn = demoTriggerFn ?? _defaultDemoTrigger,
       _reminderDelay = reminderDelay ?? defaultDelay;

  @visibleForTesting
  factory DraftReminderService.forTesting({
    required DraftRepository draftRepository,
    required DraftReminderScheduleFn scheduleFn,
    required DraftReminderCancelFn cancelFn,
    DraftReminderDemoFn? demoTriggerFn,
    Duration reminderDelay = const Duration(hours: 2),
  }) => DraftReminderService._(
    draftRepository: draftRepository,
    scheduleFn: scheduleFn,
    cancelFn: cancelFn,
    demoTriggerFn: demoTriggerFn,
    reminderDelay: reminderDelay,
  );

  static final DraftReminderService instance = DraftReminderService._();

  static const int notificationId = 6001;
  static const int demoNotificationId = 6002;
  static const Duration defaultDelay = Duration(hours: 2);
  static const String _prefKey = 'kilas_draft_reminder_enabled_v1';

  final DraftRepository _draftRepo;
  final DraftReminderScheduleFn _scheduleFn;
  final DraftReminderCancelFn _cancelFn;
  final DraftReminderDemoFn _demoTriggerFn;
  final Duration _reminderDelay;

  static const String _cancelledSignature = '__CANCELLED__';

  bool _initialized = false;
  bool _enabled = true;
  String? _lastScheduledSignature;
  Future<void> _pendingChain = Future<void>.value();

  bool get isEnabled => _enabled;

  static Future<void> _defaultSchedule({
    required int id,
    required String title,
    required String body,
    required Duration delay,
    Map<String, dynamic>? data,
  }) {
    return notificationService.scheduleDraftReminder(
      id: id,
      title: title,
      body: body,
      delay: delay,
      data: data,
    );
  }

  static Future<void> _defaultCancel(int id) {
    return notificationService.cancelDraftReminder(id);
  }

  static Future<bool> _defaultDemoTrigger({
    required int id,
    required String title,
    required String body,
    required Duration delay,
  }) {
    return notificationService.triggerDraftReminderTest(
      id: id,
      title: title,
      body: body,
      delay: delay,
    );
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(_prefKey) ?? true;
    } catch (_) {
      _enabled = true;
    }

    await _draftRepo.init();
    _draftRepo.addListener(_onDraftsChanged);
    await syncSchedule();
  }

  void _onDraftsChanged() {
    unawaited(syncSchedule());
  }

  /// Mengaktifkan atau menonaktifkan pengingat lokal terjadwal untuk draft (FR-C6).
  Future<void> setEnabled(bool value) async {
    if (_enabled == value) return;
    _enabled = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, value);
    } catch (_) {}
    await syncSchedule();
  }

  /// Menyelaraskan jadwal notifikasi lokal dengan status draft user aktif saat ini.
  Future<void> syncSchedule() {
    _pendingChain = _pendingChain.then((_) => _applySchedule()).catchError((_) {});
    return _pendingChain;
  }

  Future<void> _applySchedule() async {
    final pendingDrafts = _draftRepo.drafts
        .where(
          (d) =>
              d.status == DraftStatus.menunggu ||
              d.status == DraftStatus.gagal,
        )
        .toList(growable: false);

    if (!_enabled || pendingDrafts.isEmpty) {
      if (_lastScheduledSignature == _cancelledSignature) return;
      _lastScheduledSignature = _cancelledSignature;
      await _cancelFn(notificationId);
      return;
    }

    final count = pendingDrafts.length;
    final latest = pendingDrafts.first;
    final signature =
        '$count|${latest.id}|${latest.updatedAt.millisecondsSinceEpoch}|${_reminderDelay.inSeconds}';
    if (_lastScheduledSignature == signature) return;

    final copy = _buildReminderCopy(pendingDrafts);

    _lastScheduledSignature = signature;
    await _scheduleFn(
      id: notificationId,
      title: copy.title,
      body: copy.body,
      delay: _reminderDelay,
      data: const {'type': 'draft_reminder'},
    );
  }

  ({String title, String body}) _buildReminderCopy(
    List<DraftModel> pendingDrafts,
  ) {
    final count = pendingDrafts.length;
    final latest = pendingDrafts.first;
    final title = count == 1
        ? '1 draft laporan belum terkirim'
        : '$count draft laporan belum terkirim';

    final latestTitle = latest.title?.trim() ?? '';
    final body = (count == 1 && latestTitle.isNotEmpty)
        ? 'Draft "$latestTitle" masih tersimpan lokal. Ketuk untuk meninjau dan mengunggahnya.'
        : 'Ada $count draft laporan tersimpan di perangkat Anda. Ketuk untuk membuka Draft Laporan.';

    return (title: title, body: body);
  }

  /// Memicu notifikasi lokal pengingat draft untuk keperluan demo di Menu Testing.
  Future<bool> triggerDemoReminder({Duration delay = Duration.zero}) async {
    await _draftRepo.init();
    final pendingDrafts = _draftRepo.drafts
        .where(
          (d) =>
              d.status == DraftStatus.menunggu ||
              d.status == DraftStatus.gagal,
        )
        .toList(growable: false);

    final copy = pendingDrafts.isNotEmpty
        ? _buildReminderCopy(pendingDrafts)
        : (
            title: '1 draft laporan belum terkirim',
            body:
                'Draft "Contoh Laporan Demo" masih tersimpan lokal. Ketuk untuk meninjau dan mengunggahnya.',
          );

    return _demoTriggerFn(
      id: demoNotificationId,
      title: copy.title,
      body: copy.body,
      delay: delay,
    );
  }

  @visibleForTesting
  void disposeService() {
    if (_initialized) {
      _draftRepo.removeListener(_onDraftsChanged);
      _initialized = false;
    }
  }
}
