import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../database/draft_dao.dart';
import '../../../services/auth_session_service.dart';
import '../models/draft_model.dart';

class DraftRepository extends ChangeNotifier {
  DraftRepository._({
    DraftDao? dao,
    Future<Directory> Function()? docsDirProvider,
    this._copyMediaFiles = true,
  }) : _dao = dao ?? DraftDao(),
       _docsDirProvider = docsDirProvider ?? getApplicationDocumentsDirectory;

  @visibleForTesting
  factory DraftRepository.forTesting({
    DraftDao? dao,
    Future<Directory> Function()? docsDirProvider,
    bool copyMediaFiles = false,
  }) => DraftRepository._(
    dao: dao,
    docsDirProvider: docsDirProvider,
    copyMediaFiles: copyMediaFiles,
  );

  static final DraftRepository instance = DraftRepository._();

  static const String _legacyStorageKey = 'kilas_local_drafts_v1';
  static const String _mediaFolderName = 'kilas_draft_media';

  final DraftDao _dao;
  final Future<Directory> Function() _docsDirProvider;
  final bool _copyMediaFiles;

  final List<DraftModel> _allDrafts = [];
  String _currentUserId = '';
  bool _initialized = false;

  String get currentUserId => _currentUserId;

  bool get usesSqlite => _dao.isSupported;

  List<DraftModel> get drafts => List.unmodifiable(
    _allDrafts.where((d) => _belongsToCurrentUser(d)).toList(),
  );

  int get draftCount => drafts.length;

  bool get hasDrafts => drafts.isNotEmpty;

  bool get hasUploading =>
      drafts.any((d) => d.status == DraftStatus.mengunggah);

  bool _belongsToCurrentUser(DraftModel d) {
    if (_currentUserId.isEmpty) {
      return d.userId.isEmpty;
    }
    return d.userId == _currentUserId;
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    final savedUserId = await AuthSessionService.getSavedUserId();
    if (savedUserId.isNotEmpty) {
      _currentUserId = savedUserId;
    }

    await reloadFromStorage();
  }

  Future<void> reloadFromStorage() async {
    try {
      if (_dao.isSupported) {
        await _migrateLegacyPrefsToSqlite();
        await _dao.resetStuckUploading();
        final loaded = await _dao.loadAll();
        _allDrafts
          ..clear()
          ..addAll(loaded);
      } else {
        await _loadFromPrefsFallback();
      }
      notifyListeners();
    } catch (_) {

    }
  }

  Future<void> _migrateLegacyPrefsToSqlite() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_legacyStorageKey);
      if (raw == null || raw.isEmpty) return;

      final decoded = jsonDecode(raw);
      if (decoded is List) {
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            var draft = DraftModel.fromMap(item);
            if (draft.status == DraftStatus.mengunggah) {
              draft = draft.copyWith(status: DraftStatus.menunggu);
            }
            await _dao.upsert(draft);
          }
        }
      }
      await prefs.remove(_legacyStorageKey);
    } catch (_) {

    }
  }

  Future<void> _loadFromPrefsFallback() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_legacyStorageKey);
    _allDrafts.clear();
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            var draft = DraftModel.fromMap(item);
            if (draft.status == DraftStatus.mengunggah) {
              draft = draft.copyWith(status: DraftStatus.menunggu);
            }
            _allDrafts.add(draft);
          }
        }
      }
    }
  }

  void setCurrentUser(String userId) {
    if (_currentUserId == userId) return;
    _currentUserId = userId;
    notifyListeners();
  }

  Future<void> _persistPrefsFallback() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(_allDrafts.map((d) => d.toMap()).toList());
      await prefs.setString(_legacyStorageKey, encoded);
    } catch (_) {

    }
  }

  Future<Directory?> _draftMediaDir(String draftId) async {
    if (kIsWeb || !_copyMediaFiles) return null;
    final baseDir = await _docsDirProvider();
    final sep = Platform.pathSeparator;
    final targetDir = Directory(
      '${baseDir.path}$sep$_mediaFolderName$sep$draftId',
    );
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    return targetDir;
  }

  Future<List<String>> _persistMediaFiles(
    String draftId,
    List<String> sourcePaths,
  ) async {
    if (kIsWeb || !_copyMediaFiles || sourcePaths.isEmpty) {
      return List<String>.from(sourcePaths);
    }

    final targetDir = await _draftMediaDir(draftId);
    if (targetDir == null) return List<String>.from(sourcePaths);

    final sep = Platform.pathSeparator;
    final keptPaths = <String>[];
    final timestamp = DateTime.now().millisecondsSinceEpoch;

    for (int i = 0; i < sourcePaths.length; i++) {
      final srcPath = sourcePaths[i];
      if (srcPath.isEmpty) continue;
      final srcFile = File(srcPath);
      if (!await srcFile.exists()) continue;

      if (File(srcPath).parent.path == targetDir.path) {
        keptPaths.add(srcPath);
        continue;
      }

      final ext = srcPath.contains('.') ? srcPath.split('.').last : 'jpg';
      final destPath = '${targetDir.path}${sep}media_${timestamp}_$i.$ext';
      final copied = await srcFile.copy(destPath);
      keptPaths.add(copied.path);
    }

    try {
      final keptBasenames = keptPaths
          .map((p) => File(p).uri.pathSegments.last)
          .toSet();
      await for (final entity in targetDir.list()) {
        if (entity is File &&
            !keptBasenames.contains(entity.uri.pathSegments.last)) {
          await entity.delete();
        }
      }
    } catch (_) {}

    return keptPaths;
  }

  Future<void> _deleteDraftMediaDir(String draftId) async {
    if (kIsWeb || !_copyMediaFiles) return;
    try {
      final baseDir = await _docsDirProvider();
      final sep = Platform.pathSeparator;
      final targetDir = Directory(
        '${baseDir.path}$sep$_mediaFolderName$sep$draftId',
      );
      if (await targetDir.exists()) {
        await targetDir.delete(recursive: true);
      }
    } catch (_) {}
  }

  Future<DraftModel> saveDraft(DraftModel draft) async {
    if (!_initialized) await init();

    final effectiveUserId =
        draft.userId.isNotEmpty ? draft.userId : _currentUserId;
    final persistedPaths = await _persistMediaFiles(draft.id, draft.mediaPaths);
    final normalized = draft.copyWith(
      userId: effectiveUserId,
      mediaPaths: persistedPaths,
      status: DraftStatus.menunggu,
      clearErrorMessage: true,
      updatedAt: DateTime.now(),
    );

    final index = _allDrafts.indexWhere((d) => d.id == normalized.id);
    if (index >= 0) {
      _allDrafts[index] = normalized;
    } else {
      _allDrafts.insert(0, normalized);
    }

    if (_dao.isSupported) {
      await _dao.upsert(normalized);
    } else {
      await _persistPrefsFallback();
    }
    notifyListeners();
    return normalized;
  }

  Future<DraftModel> updateDraft(DraftModel draft) => saveDraft(draft);

  Future<void> updateStatus(
    String id,
    DraftStatus status, {
    String? errorMessage,
  }) async {
    final index = _allDrafts.indexWhere((d) => d.id == id);
    if (index < 0) return;

    final d = _allDrafts[index];
    final nextRetryCount =
        status == DraftStatus.gagal ? d.retryCount + 1 : d.retryCount;
    _allDrafts[index] = d.copyWith(
      status: status,
      errorMessage: status == DraftStatus.gagal ? errorMessage : null,
      clearErrorMessage: status != DraftStatus.gagal,
      retryCount: nextRetryCount,
    );

    if (_dao.isSupported) {
      await _dao.updateStatus(
        id,
        status,
        errorMessage: errorMessage,
        retryCount: nextRetryCount,
      );
    } else {
      await _persistPrefsFallback();
    }
    notifyListeners();
  }

  Future<void> completeUploadedDraft(String id) async {
    _allDrafts.removeWhere((d) => d.id == id);
    await _deleteDraftMediaDir(id);
    if (_dao.isSupported) {
      await _dao.deleteById(id);
    } else {
      await _persistPrefsFallback();
    }
    notifyListeners();
  }

  Future<bool> deleteDraft(String id) async {
    final index = _allDrafts.indexWhere((d) => d.id == id);
    if (index < 0) return false;
    if (_allDrafts[index].status == DraftStatus.mengunggah) {
      return false;
    }

    _allDrafts.removeAt(index);
    await _deleteDraftMediaDir(id);
    if (_dao.isSupported) {
      await _dao.deleteById(id);
    } else {
      await _persistPrefsFallback();
    }
    notifyListeners();
    return true;
  }

  DraftModel? getDraft(String id) {
    try {
      return drafts.firstWhere((d) => d.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<int> clearAll() async {
    final removable = _allDrafts
        .where(
          (d) =>
              _belongsToCurrentUser(d) && d.status != DraftStatus.mengunggah,
        )
        .toList();

    for (final draft in removable) {
      _allDrafts.removeWhere((d) => d.id == draft.id);
      await _deleteDraftMediaDir(draft.id);
    }

    if (removable.isNotEmpty) {
      if (_dao.isSupported) {
        await _dao.deleteByIds(removable.map((d) => d.id).toList());
      } else {
        await _persistPrefsFallback();
      }
      notifyListeners();
    }
    return removable.length;
  }
}
