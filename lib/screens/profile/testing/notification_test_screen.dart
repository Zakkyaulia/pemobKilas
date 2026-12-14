import 'dart:async';

import 'package:flutter/material.dart';

import '../../../main.dart';
import '../../../services/testing_api_service.dart';
import '../../report/data/draft_reminder_service.dart';
import '../../../theme/app_palette.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/home_colors.dart';
import '../../../theme/home_text_styles.dart';

/// Uji Notifikasi: memunculkan notifikasi push FCM tanpa menunggu syaratnya
/// terpenuhi, untuk demo.
///
/// Backend mengirim lewat jalur yang sama dengan notifikasi asli (tersimpan di
/// Pusat Notifikasi + push FCM), sehingga pop-up dan navigasinya identik:
/// - Pengingat harian (FR-B7) → membuka layar Buat Laporan.
/// - Milestone upvote (FR-A8) → membuka detail laporan yang dipilih.
///
/// Pilihan jeda memberi waktu untuk menutup aplikasi atau kembali ke layar
/// utama, agar terlihat pop-up tetap muncul di background/terminated.
class NotificationTestScreen extends StatefulWidget {
  const NotificationTestScreen({super.key});

  @override
  State<NotificationTestScreen> createState() => _NotificationTestScreenState();
}

class _NotificationTestScreenState extends State<NotificationTestScreen> {
  static const List<int> _delayOptions = [0, 5, 10, 30];
  static const String _draftLocal = 'draft_local';

  NotificationTestStatus? _status;
  String? _loadError;
  bool _loading = true;

  int _delaySeconds = 0;
  String? _selectedReportId;
  int _selectedMilestone = 25;

  /// Jenis notifikasi yang sedang dikirim (untuk indikator tombol).
  String? _sendingType;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final status = await TestingApiService.getStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
        if (status.milestones.isNotEmpty &&
            !status.milestones.contains(_selectedMilestone)) {
          _selectedMilestone = status.milestones.first;
        }
        final ids = status.reports.map((r) => r.id).toSet();
        if (!ids.contains(_selectedReportId)) {
          _selectedReportId = status.reports.isEmpty
              ? null
              : status.reports.first.id;
        }
      });
    } on TestingApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _send(String type) async {
    if (_sendingType != null) return;
    setState(() => _sendingType = type);
    final messenger = ScaffoldMessenger.of(context);

    try {
      final result = await TestingApiService.send(
        type: type,
        reportId: type == TestingApiService.upvoteMilestone
            ? _selectedReportId
            : null,
        milestone: type == TestingApiService.upvoteMilestone
            ? _selectedMilestone
            : null,
        delaySeconds: _delaySeconds,
      );
      if (!mounted) return;

      // Perbarui Pusat Notifikasi & badge bila dikirim langsung.
      if (!result.scheduled) {
        unawaited(notificationService.refreshNow(showNewBanner: false));
      }

      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: result.scheduled ? 4 : 3),
            content: Text(_resultMessage(result)),
          ),
        );
    } on TestingApiException catch (e) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFFDC2626),
            content: Text(e.message),
          ),
        );
    } finally {
      if (mounted) setState(() => _sendingType = null);
    }
  }

  Future<void> _sendLocalDraftReminder() async {
    if (_sendingType != null) return;
    setState(() => _sendingType = _draftLocal);
    final messenger = ScaffoldMessenger.of(context);

    try {
      final triggered = await DraftReminderService.instance.triggerDemoReminder(
        delay: Duration(seconds: _delaySeconds),
      );
      if (!mounted) return;

      final message = !triggered
          ? 'Pengingat draft lokal hanya tersedia di perangkat Android (tidak aktif di Web).'
          : _delaySeconds > 0
              ? 'Pengingat draft lokal dijadwalkan muncul dalam $_delaySeconds detik. Tutup aplikasi atau tekan Home sekarang.'
              : 'Notifikasi pengingat draft lokal ditampilkan.';

      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: _delaySeconds > 0 ? 4 : 3),
            content: Text(message),
          ),
        );
    } finally {
      if (mounted) setState(() => _sendingType = null);
    }
  }

  String _resultMessage(NotificationTestResult result) {
    if (!result.pushEnabled) {
      return 'Push FCM nonaktif di backend. Notifikasi hanya tersimpan di '
          'Pusat Notifikasi.';
    }
    if (result.pushSkippedReason == 'no_device') {
      return 'Tersimpan di Pusat Notifikasi, tetapi perangkat ini belum '
          'terdaftar untuk push. Coba keluar lalu masuk lagi.';
    }
    if (result.scheduled) {
      return 'Notifikasi muncul dalam ${result.delaySeconds} detik. '
          'Tutup aplikasi atau tekan Home sekarang.';
    }
    return 'Notifikasi dikirim.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.canvas(context),
      appBar: AppBar(
        backgroundColor: AppPalette.surface(context),
        foregroundColor: AppPalette.textPrimary(context),
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Uji Notifikasi',
          style: HomeTextStyles.headlineSm.copyWith(
            color: AppPalette.textPrimary(context),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadStatus,
        child: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading && _status == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null && _status == null) {
      return _MessageView(
        icon: Icons.cloud_off_rounded,
        message: _loadError!,
        onRetry: _loadStatus,
      );
    }

    final status = _status!;
    if (!status.enabled) {
      return _MessageView(
        icon: Icons.lock_outline_rounded,
        message:
            'Menu testing belum aktif di backend. Isi '
            'ENABLE_TEST_NOTIFICATIONS=true di .env lalu jalankan ulang server.',
        onRetry: _loadStatus,
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        _StatusCard(status: status),
        const SizedBox(height: AppSpacing.lg),
        _SectionCard(
          title: 'Jeda pengiriman',
          description:
              'Beri jeda untuk menutup aplikasi atau kembali ke layar utama, '
              'agar terlihat pop-up tetap muncul walau aplikasi tidak dibuka.',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final seconds in _delayOptions)
                ChoiceChip(
                  label: Text(seconds == 0 ? 'Langsung' : '$seconds detik'),
                  selected: _delaySeconds == seconds,
                  onSelected: (_) => setState(() => _delaySeconds = seconds),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _SectionCard(
          icon: Icons.alarm_rounded,
          iconColor: const Color(0xFFF59E0B),
          title: 'Pengingat harian',
          description:
              'Pengingat "belum melapor hari ini". Normalnya dikirim setelah '
              'pukul 16.00 WIB. Ditekan → layar Buat Laporan.',
          child: _SendButton(
            label: 'Kirim pengingat harian',
            loading: _sendingType == TestingApiService.pengingatHarian,
            onPressed: _sendingType == null
                ? () => _send(TestingApiService.pengingatHarian)
                : null,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _SectionCard(
          icon: Icons.arrow_upward_rounded,
          iconColor: const Color(0xFF1E60FF),
          title: 'Milestone upvote',
          description:
              'Normalnya dikirim saat laporanmu mencapai 25, 50, 100, lalu '
              'kelipatan 100 upvote. Ditekan → detail laporan.',
          child: _buildMilestoneForm(context, status),
        ),
        const SizedBox(height: AppSpacing.lg),
        _SectionCard(
          icon: Icons.notifications_active_outlined,
          iconColor: const Color(0xFF10B981),
          title: 'Pengingat draft lokal',
          description:
              'Notifikasi lokal terjadwal untuk draft yang belum terunggah '
              '(FR-C6). Normalnya muncul 2 jam setelah draft disimpan. '
              'Ditekan → halaman Draft Laporan.',
          child: _SendButton(
            label: 'Kirim pengingat draft lokal',
            loading: _sendingType == _draftLocal,
            onPressed: _sendingType == null ? _sendLocalDraftReminder : null,
          ),
        ),
      ],
    );
  }

  Widget _buildMilestoneForm(
    BuildContext context,
    NotificationTestStatus status,
  ) {
    if (status.reports.isEmpty) {
      return Text(
        'Kamu belum punya laporan. Buat satu laporan dulu untuk menguji '
        'notifikasi ini.',
        style: HomeTextStyles.bodySm.copyWith(
          color: AppPalette.textSecondary(context),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _selectedReportId,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Laporan',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          items: [
            for (final report in status.reports)
              DropdownMenuItem(
                value: report.id,
                child: Text(
                  '${report.title} (${report.upvoteCount} upvote)',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) => setState(() => _selectedReportId = value),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            for (final count in status.milestones)
              ChoiceChip(
                label: Text('$count upvote'),
                selected: _selectedMilestone == count,
                onSelected: (_) => setState(() => _selectedMilestone = count),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _SendButton(
          label: 'Kirim milestone upvote',
          loading: _sendingType == TestingApiService.upvoteMilestone,
          onPressed: _sendingType == null && _selectedReportId != null
              ? () => _send(TestingApiService.upvoteMilestone)
              : null,
        ),
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status});
  final NotificationTestStatus status;

  @override
  Widget build(BuildContext context) {
    final deviceReady = status.deviceCount > 0;
    return _SectionCard(
      title: 'Status',
      child: Column(
        children: [
          _StatusRow(
            ok: status.pushEnabled,
            label: status.pushEnabled
                ? 'Push FCM aktif di backend'
                : 'Push FCM nonaktif di backend (file service account tidak ditemukan)',
          ),
          const SizedBox(height: 6),
          _StatusRow(
            ok: deviceReady,
            label: deviceReady
                ? 'Perangkat terdaftar untuk push'
                : 'Perangkat belum terdaftar. Coba keluar lalu masuk lagi.',
          ),
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.ok, required this.label});
  final bool ok;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
          size: 18,
          color: ok ? const Color(0xFF10B981) : const Color(0xFFDC2626),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: HomeTextStyles.bodySm.copyWith(
              color: AppPalette.textPrimary(context),
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.child,
    this.description,
    this.icon,
    this.iconColor,
  });

  final String title;
  final String? description;
  final IconData? icon;
  final Color? iconColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppPalette.surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.divider(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: (iconColor ?? HomeColors.primary).withValues(
                      alpha: 0.12,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 18, color: iconColor),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  title,
                  style: HomeTextStyles.labelLg.copyWith(
                    color: AppPalette.textPrimary(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (description != null) ...[
            const SizedBox(height: 6),
            Text(
              description!,
              style: HomeTextStyles.bodySm.copyWith(
                color: AppPalette.textSecondary(context),
              ),
            ),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  final String label;
  final bool loading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: HomeColors.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.send_rounded, size: 18, color: Colors.white),
        label: Text(label, style: const TextStyle(color: Colors.white)),
      ),
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({
    required this.icon,
    required this.message,
    required this.onRetry,
  });

  final IconData icon;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 60),
        Icon(icon, size: 48, color: AppPalette.textSecondary(context)),
        const SizedBox(height: 16),
        Text(
          message,
          textAlign: TextAlign.center,
          style: HomeTextStyles.bodyMd.copyWith(
            color: AppPalette.textPrimary(context),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Coba lagi'),
          ),
        ),
      ],
    );
  }
}
