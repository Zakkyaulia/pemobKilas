import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../main.dart';
import '../../../services/auth_session_service.dart';
import '../../../services/report_api_service.dart';
import '../../home/data/report_repository.dart';
import '../../home/models/report_model.dart';
import '../../profile/data/user_profile_repository.dart';
import '../models/draft_model.dart';
import 'draft_repository.dart';

typedef DraftUploadExecutor = Future<ReportModel> Function(DraftModel draft);
typedef ConnectivityChecker = Future<bool> Function();

/// Layanan sinkronisasi otomatis dan manual untuk antrean draft offline (FR-C2).
///
/// - Mendengarkan perubahan status koneksi jaringan via [connectivity_plus]
/// - Mendengarkan siklus hidup aplikasi (`AppLifecycleState.resumed`)
/// - Mengunggah otomatis draft berstatus [DraftStatus.menunggu] secara berurutan
/// - Tidak mengulang otomatis draft berstatus [DraftStatus.gagal] (mencegah infinite retry loop)
class DraftSyncService with WidgetsBindingObserver {
  DraftSyncService._({
    DraftRepository? draftRepository,
    DraftUploadExecutor? uploader,
    ConnectivityChecker? connectivityChecker,
    VoidCallback? onUploadSuccess,
    this._verifyLocalMedia = true,
  }) : _draftRepo = draftRepository ?? DraftRepository.instance,
       _uploader = uploader ?? _defaultUploader,
       _connectivityChecker = connectivityChecker ?? _defaultIsOnline,
       _onUploadSuccess = onUploadSuccess ?? _defaultOnUploadSuccess;

  @visibleForTesting
  factory DraftSyncService.forTesting({
    required DraftRepository draftRepository,
    required DraftUploadExecutor uploader,
    ConnectivityChecker? connectivityChecker,
    VoidCallback? onUploadSuccess,
    bool verifyLocalMedia = false,
  }) => DraftSyncService._(
    draftRepository: draftRepository,
    uploader: uploader,
    connectivityChecker: connectivityChecker ?? () async => true,
    onUploadSuccess: onUploadSuccess ?? () {},
    verifyLocalMedia: verifyLocalMedia,
  );

  static final DraftSyncService instance = DraftSyncService._();

  final DraftRepository _draftRepo;
  final DraftUploadExecutor _uploader;
  final ConnectivityChecker _connectivityChecker;
  final VoidCallback _onUploadSuccess;
  final bool _verifyLocalMedia;

  static void _defaultOnUploadSuccess() {
    unawaited(UserProfileRepository.instance.fetchMyStats());
    unawaited(UserProfileRepository.instance.fetchMyActivities());
  }

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _initialized = false;
  bool _isSyncing = false;

  bool get isSyncing => _isSyncing;

  /// Mengecek apakah perangkat saat ini memiliki koneksi jaringan aktif.
  Future<bool> checkOnline() => _connectivityChecker();

  static Future<ReportModel> _defaultUploader(DraftModel draft) {
    return ReportRepository.instance.submitNewReport(
      title: draft.title!.trim(),
      description: draft.description!.trim(),
      category: draft.selectedCategory,
      latitude: draft.latitude!,
      longitude: draft.longitude!,
      locationName: draft.locationName,
      mediaPaths: draft.mediaPaths,
    );
  }

  static Future<bool> _defaultIsOnline() async {
    try {
      final results = await Connectivity().checkConnectivity();
      return results.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      return true;
    }
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    await _draftRepo.init();
    WidgetsBinding.instance.addObserver(this);

    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online) {
        syncPendingDrafts();
      }
    });

    await syncPendingDrafts();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      syncPendingDrafts();
    }
  }

  /// Memvalidasi kelengkapan data draft sebelum dikirim ke endpoint `POST /api/reports`.
  String? _validateDraftForUpload(DraftModel draft) {
    final title = draft.title?.trim() ?? '';
    final description = draft.description?.trim() ?? '';

    if (draft.mediaPaths.isEmpty) {
      return 'Lampirkan minimal 1 foto atau video sebelum mengunggah.';
    }
    if (_verifyLocalMedia && !kIsWeb) {
      final hasExisting = draft.mediaPaths.any((p) => File(p).existsSync());
      if (!hasExisting) {
        return 'Berkas media lokal draft sudah tidak ditemukan di perangkat.';
      }
    }
    if (title.length < 3) {
      return 'Judul laporan minimal 3 karakter.';
    }
    if (description.length < 5) {
      return 'Keterangan laporan minimal 5 karakter.';
    }
    if (draft.latitude == null || draft.longitude == null) {
      return 'Koordinat GPS belum terkunci pada draft ini.';
    }
    return null;
  }

  /// Mengunggah satu draft secara manual (tombol "Unggah Sekarang").
  Future<({bool success, String message})> uploadSingleDraft(
    String draftId,
  ) async {
    final draft = _draftRepo.getDraft(draftId);
    if (draft == null) {
      return (success: false, message: 'Draft tidak ditemukan.');
    }
    if (draft.status == DraftStatus.mengunggah) {
      return (success: false, message: 'Draft sedang dalam proses unggah.');
    }

    final token = await AuthSessionService.getToken();
    if (token == null || token.isEmpty) {
      return (
        success: false,
        message: 'Silakan masuk kembali sebelum mengunggah draft.',
      );
    }

    final validationError = _validateDraftForUpload(draft);
    if (validationError != null) {
      await _draftRepo.updateStatus(
        draft.id,
        DraftStatus.gagal,
        errorMessage: validationError,
      );
      return (success: false, message: validationError);
    }

    final online = await _connectivityChecker();
    if (!online) {
      const msg = 'Perangkat sedang offline. Sambungkan internet untuk mengunggah.';
      await _draftRepo.updateStatus(
        draft.id,
        DraftStatus.gagal,
        errorMessage: msg,
      );
      return (success: false, message: msg);
    }

    return _executeUpload(draft, showToast: false);
  }

  /// Memproses seluruh draft berstatus [DraftStatus.menunggu] secara berurutan.
  ///
  /// Jika [includeFailed] bernilai `true` (aksi manual "Unggah Semua"), draft
  /// berstatus [DraftStatus.gagal] juga ikut dicoba ulang.
  Future<({int uploaded, int failed})> syncPendingDrafts({
    bool includeFailed = false,
  }) async {
    if (_isSyncing) return (uploaded: 0, failed: 0);

    final token = await AuthSessionService.getToken();
    if (token == null || token.isEmpty) {
      return (uploaded: 0, failed: 0);
    }

    final candidates = _draftRepo.drafts.where((d) {
      if (d.status == DraftStatus.menunggu) return true;
      if (includeFailed && d.status == DraftStatus.gagal) return true;
      return false;
    }).toList();

    if (candidates.isEmpty) return (uploaded: 0, failed: 0);

    final online = await _connectivityChecker();
    if (!online) return (uploaded: 0, failed: 0);

    _isSyncing = true;
    int uploaded = 0;
    int failed = 0;

    try {
      for (final draft in candidates) {
        final latest = _draftRepo.getDraft(draft.id);
        if (latest == null) continue;

        final validationError = _validateDraftForUpload(latest);
        if (validationError != null) {
          await _draftRepo.updateStatus(
            latest.id,
            DraftStatus.gagal,
            errorMessage: validationError,
          );
          failed += 1;
          continue;
        }

        final res = await _executeUpload(latest, showToast: !includeFailed);
        if (res.success) {
          uploaded += 1;
        } else {
          failed += 1;
        }
      }
    } finally {
      _isSyncing = false;
    }

    return (uploaded: uploaded, failed: failed);
  }

  Future<({bool success, String message})> _executeUpload(
    DraftModel draft, {
    required bool showToast,
  }) async {
    await _draftRepo.updateStatus(draft.id, DraftStatus.mengunggah);

    try {
      await _uploader(draft);
      await _draftRepo.completeUploadedDraft(draft.id);

      // Segarkan statistik & riwayat aktivitas pengguna
      _onUploadSuccess();

      final successMsg = 'Draft "${draft.displayTitle}" berhasil diunggah.';
      if (showToast) {
        _showGlobalSnackBar(successMsg, isError: false);
      }
      return (success: true, message: successMsg);
    } on ReportException catch (e) {
      await _draftRepo.updateStatus(
        draft.id,
        DraftStatus.gagal,
        errorMessage: e.message,
      );
      return (success: false, message: e.message);
    } catch (e) {
      final msg = 'Gagal mengunggah draft: $e';
      await _draftRepo.updateStatus(
        draft.id,
        DraftStatus.gagal,
        errorMessage: msg,
      );
      return (success: false, message: msg);
    }
  }

  void _showGlobalSnackBar(String message, {required bool isError}) {
    final overlayContext = navigatorKey.currentState?.overlay?.context;
    if (overlayContext == null) return;
    ScaffoldMessenger.of(overlayContext)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
              isError ? const Color(0xFFEF4444) : const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void dispose() {
    _connectivitySub?.cancel();
    _connectivitySub = null;
    if (_initialized) {
      WidgetsBinding.instance.removeObserver(this);
      _initialized = false;
    }
  }
}
