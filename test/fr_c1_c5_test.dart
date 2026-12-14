import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pemob_kilas/database/app_database.dart';
import 'package:pemob_kilas/database/draft_dao.dart';
import 'package:pemob_kilas/routes/app_routes.dart';
import 'package:pemob_kilas/screens/home/models/report_model.dart';
import 'package:pemob_kilas/screens/notification/data/notification_repository.dart';
import 'package:pemob_kilas/screens/notification/models/notification_model.dart';
import 'package:pemob_kilas/screens/notification/notification_screen.dart';
import 'package:pemob_kilas/screens/profile/data/user_profile_repository.dart';
import 'package:pemob_kilas/screens/profile/models/user_profile_model.dart';
import 'package:pemob_kilas/screens/profile/settings_screen.dart';
import 'package:pemob_kilas/screens/report/create_report_screen.dart';
import 'package:pemob_kilas/screens/report/data/draft_reminder_service.dart';
import 'package:pemob_kilas/screens/report/data/draft_repository.dart';
import 'package:pemob_kilas/screens/report/data/draft_sync_service.dart';
import 'package:pemob_kilas/screens/report/models/draft_model.dart';
import 'package:pemob_kilas/services/auth_session_service.dart';
import 'package:pemob_kilas/services/report_api_service.dart';
import 'package:pemob_kilas/services/user_api_service.dart';
import 'package:pemob_kilas/theme/app_theme.dart';
import 'package:pemob_kilas/theme/home_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

ReportModel _sampleReport(String id) => ReportModel.fromMap({
  'id': id,
  'user_id': 'user-1',
  'author_name': 'Mahasiswa UNAND',
  'author_username': 'mhs',
  'category': 'kondisi_kampus',
  'title': 'Laporan $id',
  'description': 'Deskripsi laporan $id',
  'media': [],
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  AppDatabase createTestDb() => AppDatabase.forTesting(
    factory: databaseFactoryFfiNoIsolate,
    path: inMemoryDatabasePath,
  );

  group('FR-C1: Pusat Notifikasi (REST API tanpa Firebase)', () {
    test('Memuat items + unreadCount, tandai dibaca, dan hapus', () async {
      final calls = <String>[];
      final repo = NotificationRepository.forTesting(
        client: MockClient((request) async {
          calls.add('${request.method} ${request.url.path}');
          if (request.method == 'GET' && request.url.path == '/api/notifications') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'items': [
                    {
                      'id': 'n-1',
                      'type': 'upvote_milestone',
                      'title': '5 Upvote',
                      'body': 'Laporan mencapai 5 upvote',
                      'timestamp': '2026-12-09T01:00:00Z',
                      'is_read': false,
                      'report_id': 'rep-1',
                    },
                    {
                      'id': 'n-2',
                      'type': 'pengingat_harian',
                      'title': 'Belum melapor hari ini',
                      'body': 'Yuk bagikan kondisi kampus',
                      'timestamp': '2026-12-08T09:00:00Z',
                      'is_read': true,
                      'report_id': null,
                    },
                  ],
                  'unread_count': 1,
                },
              }),
              200,
            );
          }
          return http.Response('{"success":true,"data":{}}', 200);
        }),
      );

      final fetched = await repo.fetchNotificationsFromBackend();
      expect(fetched, isTrue);
      expect(repo.items.length, 2);
      expect(repo.unreadCount, 1);
      expect(repo.items.first.reportId, 'rep-1');

      await repo.markAsRead('n-1');
      expect(repo.unreadCount, 0);
      expect(calls, contains('PATCH /api/notifications/n-1/read'));

      await repo.remove('n-2');
      expect(repo.items.length, 1);
      expect(calls, contains('DELETE /api/notifications/n-2'));

      await repo.clearAll();
      expect(repo.items, isEmpty);
      expect(calls, contains('DELETE /api/notifications'));
    });

    test('Preferensi pengingat harian mengirim PATCH /api/users/me/preferences', () async {
      SharedPreferences.setMockInitialValues({'kilas_auth_token': 'jwt-token'});
      Map<String, dynamic>? sentBody;

      final ok = await UserApiService.updateDailyReminderPreference(
        false,
        client: MockClient((request) async {
          expect(request.method, 'PATCH');
          expect(request.url.path, '/api/users/me/preferences');
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response('{"success":true,"data":{}}', 200);
        }),
      );

      expect(ok, isTrue);
      expect(sentBody?['pengingat_aktif'], isFalse);
      expect(sentBody?['dailyReminderEnabled'], isFalse);
    });

    testWidgets('Mengetuk notifikasi pengingat harian di Pusat Notifikasi menandai dibaca & membuka Buat Laporan', (
      tester,
    ) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.reset();
        NotificationRepository.instance.reset();
      });

      NotificationRepository.instance.reset();
      NotificationRepository.instance.add(
        NotificationItem(
          id: 'rem-1',
          type: NotifType.pengingat,
          title: 'Kampus hari ini aman-aman aja?',
          body: 'Kamu belum lapor apa-apa hari ini.',
          timestamp: DateTime.now(),
          isRead: false,
        ),
      );

      String? navigatedRoute;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light.copyWith(
            extensions: <ThemeExtension<dynamic>>[StatusColors.light],
          ),
          routes: {
            AppRoutes.createReport: (_) {
              navigatedRoute = AppRoutes.createReport;
              return const Scaffold(body: Text('Halaman Buat Laporan'));
            },
          },
          home: const NotificationScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Kampus hari ini aman-aman aja?'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(NotificationRepository.instance.items.single.isRead, isTrue);
      expect(navigatedRoute, AppRoutes.createReport);
      expect(find.text('Halaman Buat Laporan'), findsOneWidget);
    });
  });

  group('FR-C2, FR-C3, FR-C4: Draft Offline (SQLite), Edit, Hapus, & Auto-Sync', () {
    test('Persistensi SQLite, isolasi user, media lokal, edit tanpa duplikasi, dan guard hapus saat mengunggah', () async {
      SharedPreferences.setMockInitialValues({});
      final tempRoot = await Directory.systemTemp.createTemp('kilas_draft_test_');
      final db = createTestDb();
      addTearDown(() async {
        await db.close();
        if (await tempRoot.exists()) {
          await tempRoot.delete(recursive: true);
        }
      });

      final sourceImage = File('${tempRoot.path}/picked.jpg');
      await sourceImage.writeAsBytes([1, 2, 3, 4]);

      final dao = DraftDao(database: db);
      final repo = DraftRepository.forTesting(
        dao: dao,
        docsDirProvider: () async => tempRoot,
        copyMediaFiles: true,
      );
      await repo.init();
      expect(repo.usesSqlite, isTrue);
      repo.setCurrentUser('user-a');

      final saved = await repo.saveDraft(
        DraftModel(
          id: 'draft-1',
          userId: 'user-a',
          title: 'Lampu Jalan Mati',
          description: 'Dekat gerbang lama UNAND',
          selectedCategory: 'Kondisi Kampus',
          mediaPaths: [sourceImage.path],
          latitude: -0.9142,
          longitude: 100.4608,
          createdAt: DateTime(2026, 12, 9),
          updatedAt: DateTime(2026, 12, 9),
        ),
      );

      expect(repo.draftCount, 1);
      expect(saved.mediaTypes, ['image']);
      expect(saved.mediaPaths.single, isNot(sourceImage.path));
      expect(File(saved.mediaPaths.single).existsSync(), isTrue);

      // Simulasikan restart aplikasi dengan membaca ulang dari SQLite (DraftRepository baru)
      final reopenedRepo = DraftRepository.forTesting(
        dao: dao,
        docsDirProvider: () async => tempRoot,
        copyMediaFiles: true,
      );
      await reopenedRepo.init();
      reopenedRepo.setCurrentUser('user-a');
      expect(reopenedRepo.draftCount, 1);
      expect(reopenedRepo.getDraft('draft-1')?.title, 'Lampu Jalan Mati');
      expect(reopenedRepo.getDraft('draft-1')?.mediaPaths, saved.mediaPaths);

      // Isolasi akun: user-b tidak boleh melihat draft milik user-a
      repo.setCurrentUser('user-b');
      expect(repo.draftCount, 0);
      repo.setCurrentUser('user-a');
      expect(repo.draftCount, 1);

      // Edit draft tanpa duplikasi dan status di-reset ke menunggu
      await repo.updateStatus('draft-1', DraftStatus.gagal, errorMessage: 'Timeout');
      final edited = await repo.updateDraft(
        saved.copyWith(title: 'Lampu Jalan Mati Total'),
      );
      expect(repo.draftCount, 1);
      expect(edited.title, 'Lampu Jalan Mati Total');
      expect(edited.status, DraftStatus.menunggu);
      expect(edited.errorMessage, isNull);

      // Pastikan status reset saat reload bila sempat tertahan di mengunggah
      await repo.updateStatus('draft-1', DraftStatus.mengunggah);
      final deletedWhileUploading = await repo.deleteDraft('draft-1');
      expect(deletedWhileUploading, isFalse);
      expect(repo.draftCount, 1);

      await reopenedRepo.reloadFromStorage();
      expect(reopenedRepo.getDraft('draft-1')?.status, DraftStatus.menunggu);

      // Setelah status menunggu, delete menghapus draft dari SQLite & file media salinan
      await repo.updateStatus('draft-1', DraftStatus.menunggu);
      final deleted = await repo.deleteDraft('draft-1');
      expect(deleted, isTrue);
      expect(repo.draftCount, 0);
      expect(await dao.loadAll(), isEmpty);
      expect(File(saved.mediaPaths.single).existsSync(), isFalse);
    });

    test('Migrasi otomatis data draft lama dari SharedPreferences ke SQLite', () async {
      final legacyDraft = DraftModel(
        id: 'legacy-1',
        userId: 'user-a',
        title: 'Draft Lama',
        description: 'Tersimpan sebelum migrasi SQLite',
        mediaPaths: const ['/tmp/legacy.jpg'],
        latitude: -0.9142,
        longitude: 100.4608,
        createdAt: DateTime(2026, 12, 8),
        updatedAt: DateTime(2026, 12, 8),
      );
      SharedPreferences.setMockInitialValues({
        'kilas_local_drafts_v1': jsonEncode([legacyDraft.toMap()]),
      });

      final db = createTestDb();
      addTearDown(() => db.close());
      final dao = DraftDao(database: db);
      final repo = DraftRepository.forTesting(dao: dao, copyMediaFiles: false);
      await repo.init();
      repo.setCurrentUser('user-a');

      expect(repo.draftCount, 1);
      expect(repo.getDraft('legacy-1')?.title, 'Draft Lama');
      expect((await dao.loadAll()).single.id, 'legacy-1');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('kilas_local_drafts_v1'), isNull);
    });

    test('Auto-sync hanya memproses status Menunggu dan tidak terjebak infinite retry loop saat gagal', () async {
      SharedPreferences.setMockInitialValues({'kilas_auth_token': 'jwt-token'});
      await AuthSessionService.saveSession(
        identifier: 'test@gmail.com',
        token: 'jwt-token',
        userData: {'user_id': 'user-a', 'email': 'test@gmail.com', 'username': 'test', 'nama': 'Test'},
      );

      final db = createTestDb();
      addTearDown(() => db.close());
      final repo = DraftRepository.forTesting(
        dao: DraftDao(database: db),
        copyMediaFiles: false,
      );
      await repo.init();
      repo.setCurrentUser('user-a');

      await repo.saveDraft(
        DraftModel(
          id: 'd-ok',
          userId: 'user-a',
          title: 'Jalan Berlubang',
          description: 'Dekat bundaran fakultas teknik',
          mediaPaths: ['/tmp/foto.jpg'],
          latitude: -0.9142,
          longitude: 100.4608,
          createdAt: DateTime(2026, 12, 9),
          updatedAt: DateTime(2026, 12, 9),
        ),
      );
      await repo.saveDraft(
        DraftModel(
          id: 'd-fail',
          userId: 'user-a',
          title: 'Di Luar Kampus',
          description: 'Koordinat berada di luar batas kampus',
          mediaPaths: ['/tmp/foto2.jpg'],
          latitude: -0.9500,
          longitude: 100.3500,
          createdAt: DateTime(2026, 12, 9),
          updatedAt: DateTime(2026, 12, 9),
        ),
      );

      int failAttempts = 0;
      final syncService = DraftSyncService.forTesting(
        draftRepository: repo,
        connectivityChecker: () async => true,
        verifyLocalMedia: false,
        uploader: (draft) async {
          if (draft.id == 'd-fail') {
            failAttempts++;
            throw const ReportException('Lokasi berada di luar radius kampus UNAND');
          }
          return _sampleReport('created-1');
        },
      );

      final firstRun = await syncService.syncPendingDrafts();
      expect(firstRun.uploaded, 1);
      expect(firstRun.failed, 1);
      expect(repo.draftCount, 1);
      expect(repo.getDraft('d-fail')?.status, DraftStatus.gagal);
      expect(repo.getDraft('d-fail')?.errorMessage, contains('luar radius'));

      // Panggil auto-sync lagi -> draft gagal TIDAK dicoba ulang otomatis (no infinite loop)
      final secondRun = await syncService.syncPendingDrafts();
      expect(secondRun.uploaded, 0);
      expect(secondRun.failed, 0);
      expect(failAttempts, 1);
    });

    testWidgets(
      'Menekan Kirim Laporan Sekarang saat offline otomatis simpan draft dan tampilkan pesan mengambang',
      (tester) async {
        GoogleFonts.config.allowRuntimeFetching = false;
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(900, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        late Directory tempDir;
        late File mediaFile;
        await tester.runAsync(() async {
          tempDir = await Directory.systemTemp.createTemp('kilas_off_ui_');
          mediaFile = File('${tempDir.path}/bukti.png');
          // 1x1 transparent PNG valid agar Image.file tidak memicu error decode.
          await mediaFile.writeAsBytes([
            0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
            0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
            0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
            0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
            0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
            0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
            0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
            0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
            0x42, 0x60, 0x82,
          ]);
        });

        final repo = DraftRepository.forTesting(
          copyMediaFiles: false,
        );
        await repo.init();
        final activeUserId = UserProfileRepository.instance.profile.userId;
        repo.setCurrentUser(activeUserId);

        final initialDraft = DraftModel(
          id: 'draft-offline-1',
          userId: activeUserId,
          title: 'AC Mati di FTI',
          description: 'Ruang kuliah panas sejak pagi.',
          selectedCategory: 'Kondisi Kampus',
          mediaPaths: [mediaFile.path],
          locationName: 'Gedung FTI UNAND',
          coordinates: '-0.914200, 100.460800',
          latitude: -0.9142,
          longitude: 100.4608,
          status: DraftStatus.menunggu,
          createdAt: DateTime(2026, 12, 13, 7, 0),
          updatedAt: DateTime(2026, 12, 13, 7, 0),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light.copyWith(
              extensions: <ThemeExtension<dynamic>>[StatusColors.light],
            ),
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(ctx).push(
                        MaterialPageRoute(
                          builder: (_) => CreateReportScreen(
                            initialDraft: initialDraft,
                            connectivityChecker: () async => false,
                            draftRepository: repo,
                          ),
                        ),
                      );
                    },
                    child: const Text('Buka Form'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Buka Form'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        final submitButton = find.text('Kirim Laporan Sekarang');
        await tester.ensureVisible(submitButton);
        await tester.pump();
        await tester.tap(submitButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));

        expect(repo.draftCount, 1);
        expect(repo.drafts.single.title, 'AC Mati di FTI');
        expect(repo.drafts.single.status, DraftStatus.menunggu);
        expect(
          find.text(
            'Anda sedang offline. Laporan disimpan otomatis ke dalam draft laporan.',
          ),
          findsOneWidget,
        );

        final snackBars = tester.widgetList<SnackBar>(find.byType(SnackBar)).toList();
        expect(snackBars, isNotEmpty);
        expect(snackBars.last.behavior, SnackBarBehavior.floating);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 5));
        await tester.runAsync(() => tempDir.delete(recursive: true));
      },
    );
  });

  group('FR-C5: Riwayat Aktivitas Pribadi', () {
    test('Memetakan semua 5 jenis actionType dari backend', () {
      final codes = [
        ('CREATE_REPORT', ActivityActionType.buatLaporan),
        ('UPDATE_REPORT', ActivityActionType.ubahLaporan),
        ('DELETE_REPORT', ActivityActionType.hapusLaporan),
        ('UPVOTE_REPORT', ActivityActionType.upvote),
        ('BOOKMARK_REPORT', ActivityActionType.bookmark),
      ];

      for (final (code, expected) in codes) {
        final item = ActivityLogItem.fromMap({
          'id': 'act-$code',
          'action_code': code,
          'action_type': code,
          'title': 'Aktivitas $code',
          'description': 'Judul Laporan',
          'timestamp': '2026-12-09T02:00:00Z',
          'report_id': code == 'DELETE_REPORT' ? null : 'rep-1',
        });
        expect(item.actionType, expected);
      }
    });

    test('getMyActivities mengirim filter type & tanggal dan mendukung hapus satuan/semua', () async {
      SharedPreferences.setMockInitialValues({'kilas_auth_token': 'jwt-token'});
      Uri? requestedUri;
      final deletedPaths = <String>[];

      final list = await UserApiService.getMyActivities(
        type: 'UPVOTE_REPORT',
        startDate: '2026-12-01',
        endDate: '2026-12-09',
        client: MockClient((request) async {
          requestedUri = request.url;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 'act-1',
                  'action_code': 'UPVOTE_REPORT',
                  'action_type': 'upvote',
                  'title': 'Anda menyukai (upvote) laporan',
                  'description': 'AC Ruang C204 Mati',
                  'timestamp': '2026-12-09T02:00:00Z',
                  'report_id': 'rep-1',
                },
              ],
            }),
            200,
          );
        }),
      );

      expect(requestedUri?.queryParameters['type'], 'UPVOTE_REPORT');
      expect(requestedUri?.queryParameters['startDate'], '2026-12-01');
      expect(requestedUri?.queryParameters['endDate'], '2026-12-09');
      expect(list.single.actionType, ActivityActionType.upvote);

      await UserApiService.deleteMyActivity(
        'act-1',
        client: MockClient((request) async {
          deletedPaths.add('${request.method} ${request.url.path}');
          return http.Response('{"success":true,"data":{}}', 200);
        }),
      );
      await UserApiService.clearMyActivities(
        client: MockClient((request) async {
          deletedPaths.add('${request.method} ${request.url.path}');
          return http.Response('{"success":true,"data":{}}', 200);
        }),
      );

      expect(deletedPaths, [
        'DELETE /api/users/me/activities/act-1',
        'DELETE /api/users/me/activities',
      ]);
    });
  });

  group('FR-C6: Pengingat Lokal Terjadwal untuk Draft Belum Terunggah', () {
    test('Menjadwalkan pengingat saat ada draft menunggu/gagal dan membatalkannya saat bersih atau dinonaktifkan', () async {
      SharedPreferences.setMockInitialValues({});
      final db = createTestDb();
      final repo = DraftRepository.forTesting(
        dao: DraftDao(database: db),
        copyMediaFiles: false,
      );
      await repo.init();
      repo.setCurrentUser('user-c6');

      final scheduledCalls = <Map<String, dynamic>>[];
      final cancelledIds = <int>[];

      final reminder = DraftReminderService.forTesting(
        draftRepository: repo,
        reminderDelay: const Duration(hours: 2),
        scheduleFn: ({
          required int id,
          required String title,
          required String body,
          required Duration delay,
          Map<String, dynamic>? data,
        }) async {
          scheduledCalls.add({
            'id': id,
            'title': title,
            'body': body,
            'delay': delay,
            'data': data,
          });
        },
        cancelFn: (id) async {
          cancelledIds.add(id);
        },
      );
      addTearDown(() async {
        reminder.disposeService();
        await db.close();
      });

      await reminder.init();
      // Awalnya kosong -> dibatalkan 1x untuk bersihkan jadwal lama.
      expect(scheduledCalls, isEmpty);
      expect(cancelledIds, [DraftReminderService.notificationId]);

      // Tambah draft menunggu -> menjadwalkan pengingat lokal.
      await repo.saveDraft(
        DraftModel(
          id: 'c6-1',
          userId: 'user-c6',
          title: 'AC Bocor',
          description: 'Lantai 2',
          selectedCategory: 'Kondisi Kampus',
          mediaPaths: const [],
          status: DraftStatus.menunggu,
          createdAt: DateTime(2026, 12, 13, 8, 0),
          updatedAt: DateTime(2026, 12, 13, 8, 0),
        ),
      );
      await reminder.syncSchedule();

      expect(scheduledCalls.length, 1);
      expect(scheduledCalls.single['title'], '1 draft laporan belum terkirim');
      expect(scheduledCalls.single['body'], contains('AC Bocor'));
      expect(scheduledCalls.single['delay'], const Duration(hours: 2));
      expect(scheduledCalls.single['data'], {'type': 'draft_reminder'});

      // Sync ulang tanpa perubahan tidak menjadwalkan ulang.
      await reminder.syncSchedule();
      expect(scheduledCalls.length, 1);

      // Nonaktifkan preferensi -> jadwal dibatalkan.
      await reminder.setEnabled(false);
      expect(cancelledIds.length, 2);

      // Aktifkan kembali -> dijadwalkan lagi.
      await reminder.setEnabled(true);
      expect(scheduledCalls.length, 2);

      // Draft selesai diunggah / dihapus -> jadwal dibatalkan.
      await repo.completeUploadedDraft('c6-1');
      await reminder.syncSchedule();
      expect(cancelledIds.length, 3);
    });

    testWidgets('SettingsScreen menampilkan opsi Pengingat Draft Lokal tanpa error ListTile/DecoratedBox', (
      tester,
    ) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light.copyWith(
            extensions: <ThemeExtension<dynamic>>[StatusColors.light],
          ),
          home: const SettingsScreen(),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Pengingat Draft Lokal'), findsOneWidget);
      expect(find.text('Menu Testing'), findsOneWidget);
    });

    test('triggerDemoReminder memakai draft aktif atau teks demo dengan jeda pilihan', () async {
      SharedPreferences.setMockInitialValues({});
      final db = createTestDb();
      final repo = DraftRepository.forTesting(
        dao: DraftDao(database: db),
        copyMediaFiles: false,
      );
      await repo.init();
      repo.setCurrentUser('user-demo');

      final demoCalls = <Map<String, dynamic>>[];
      final reminder = DraftReminderService.forTesting(
        draftRepository: repo,
        scheduleFn: ({
          required int id,
          required String title,
          required String body,
          required Duration delay,
          Map<String, dynamic>? data,
        }) async {},
        cancelFn: (_) async {},
        demoTriggerFn: ({
          required int id,
          required String title,
          required String body,
          required Duration delay,
        }) async {
          demoCalls.add({
            'id': id,
            'title': title,
            'body': body,
            'delay': delay,
          });
          return true;
        },
      );
      addTearDown(() async {
        reminder.disposeService();
        await db.close();
      });

      // Saat belum ada draft: pakai teks contoh demo
      final okEmpty = await reminder.triggerDemoReminder(
        delay: const Duration(seconds: 5),
      );
      expect(okEmpty, isTrue);
      expect(demoCalls.last['id'], DraftReminderService.demoNotificationId);
      expect(demoCalls.last['body'], contains('Contoh Laporan Demo'));
      expect(demoCalls.last['delay'], const Duration(seconds: 5));

      // Saat ada draft asli: pakai judul draft asli
      await repo.saveDraft(
        DraftModel(
          id: 'demo-1',
          userId: 'user-demo',
          title: 'Keran Bocor',
          description: 'Toilet lantai 1',
          selectedCategory: 'Kondisi Kampus',
          mediaPaths: const [],
          status: DraftStatus.menunggu,
          createdAt: DateTime(2026, 12, 13, 9, 0),
          updatedAt: DateTime(2026, 12, 13, 9, 0),
        ),
      );
      final okWithDraft = await reminder.triggerDemoReminder();
      expect(okWithDraft, isTrue);
      expect(demoCalls.last['body'], contains('Keran Bocor'));
      expect(demoCalls.last['delay'], Duration.zero);
    });
  });
}

