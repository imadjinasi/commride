import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/ride_join_api.dart';
import '../../ride_join/join_links.dart';

/// Leader-only sheet: QR, code and WhatsApp share for the Ride's join link.
Future<void> showRideJoinLinkSheet(
  BuildContext context, {
  required String rideId,
  required String rideTitle,
  required RideJoinApi api,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (BuildContext context) =>
        RideJoinLinkSheet(rideId: rideId, rideTitle: rideTitle, api: api),
  );
}

class RideJoinLinkSheet extends StatefulWidget {
  const RideJoinLinkSheet({
    required this.rideId,
    required this.rideTitle,
    required this.api,
    this.openUrl = _openExternal,
    super.key,
  });

  final String rideId;
  final String rideTitle;
  final RideJoinApi api;

  /// Replaced in tests.
  final Future<bool> Function(Uri uri) openUrl;

  @override
  State<RideJoinLinkSheet> createState() => _RideJoinLinkSheetState();
}

Future<bool> _openExternal(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

class _RideJoinLinkSheetState extends State<RideJoinLinkSheet> {
  String? _code;
  String? _error;
  bool _working = true;

  @override
  void initState() {
    super.initState();
    _load(reset: false);
  }

  Future<void> _load({required bool reset}) async {
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final String code = await widget.api.joinCode(
        widget.rideId,
        reset: reset,
      );
      if (mounted) {
        setState(() => _code = code);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Link belum dapat dibuat. Periksa koneksi lalu coba lagi.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _working = false);
      }
    }
  }

  String get _message =>
      JoinLinks.shareMessage(rideTitle: widget.rideTitle, code: _code!);

  Future<void> _sendToWhatsApp() async {
    final Uri uri = Uri.https('wa.me', '/', <String, String>{'text': _message});
    final bool opened = await widget.openUrl(uri);
    if (!opened && mounted) {
      await _copy(note: 'WhatsApp tidak terbuka. Pesan sudah disalin.');
    }
  }

  Future<void> _copy({String note = 'Pesan & link sudah disalin.'}) async {
    await Clipboard.setData(ClipboardData(text: _message));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(note)));
    }
  }

  Future<void> _reset() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Ganti link?'),
        content: const Text(
          'Link dan kode lama langsung tidak berlaku. Rider yang sudah '
          'bergabung tetap ikut. Bagikan link baru ke grup.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Ganti link'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await _load(reset: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String? code = _code;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Ajak Rider ikut', style: text.headlineSmall),
            const SizedBox(height: 4),
            Text(
              'Siapa pun yang punya link ini bisa ikut Ride dan melihat '
              'posisi rombongan saat riding. Bagikan hanya ke grup Anda.',
              style: text.bodyMedium,
            ),
            const SizedBox(height: 20),
            if (_working && code == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (code == null)
              Text(
                _error ?? '',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              )
            else ...<Widget>[
              Center(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    // QR scanners need dark-on-light, also in dark mode.
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: QrImageView(
                    key: const ValueKey<String>('ride-join-qr'),
                    data: JoinLinks.shareUrl(code).toString(),
                    size: 200,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Kode',
                style: text.labelMedium,
                textAlign: TextAlign.center,
              ),
              SelectableText(
                JoinLinks.display(code),
                textAlign: TextAlign.center,
                style: text.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _working ? null : _sendToWhatsApp,
                icon: const Icon(Icons.send),
                label: const Text('Kirim ke WhatsApp'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _working ? null : () => _copy(),
                icon: const Icon(Icons.copy),
                label: const Text('Salin link'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _working ? null : _reset,
                child: const Text('Ganti link (link lama tidak berlaku)'),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
