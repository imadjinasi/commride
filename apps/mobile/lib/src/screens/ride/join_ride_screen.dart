import 'package:flutter/material.dart';

import '../../api/ride_join_api.dart';
import '../../formatting/ride_dates.dart';
import '../../models/club_ride.dart';
import '../../ride_join/join_links.dart';

/// Opened from a shared link or a typed code. Pops `true` after joining.
class JoinRideScreen extends StatefulWidget {
  const JoinRideScreen({required this.code, required this.api, super.key});

  final String code;
  final RideJoinApi api;

  @override
  State<JoinRideScreen> createState() => _JoinRideScreenState();
}

class _JoinRideScreenState extends State<JoinRideScreen> {
  late Future<RideJoinPreview> _preview;
  bool _joining = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _preview = widget.api.preview(widget.code);
  }

  Future<void> _join() async {
    setState(() {
      _joining = true;
      _error = null;
    });
    try {
      await widget.api.join(widget.code);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Anda sudah ikut Ride ini.')),
      );
      Navigator.of(context).pop(true);
    } on RideJoinApiException catch (error) {
      if (mounted) {
        setState(() => _error = _messageFor(error));
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'Belum bisa bergabung. Periksa koneksi lalu coba lagi.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _joining = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gabung Ride')),
      body: SafeArea(
        child: FutureBuilder<RideJoinPreview>(
          future: _preview,
          builder: (BuildContext context, AsyncSnapshot<RideJoinPreview> snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              final Object? error = snap.error;
              return _Message(
                icon: Icons.link_off,
                title: error is RideJoinApiException && error.statusCode == 404
                    ? 'Kode ${JoinLinks.display(widget.code)} tidak berlaku'
                    : 'Ride belum dapat dimuat',
                body: error is RideJoinApiException && error.statusCode == 404
                    ? 'Mungkin Leader sudah mengganti link. Minta link terbaru '
                          'di grup.'
                    : 'Periksa koneksi lalu coba lagi.',
                action: error is RideJoinApiException && error.statusCode == 404
                    ? null
                    : () => setState(
                        () => _preview = widget.api.preview(widget.code),
                      ),
              );
            }
            return _body(context, snap.requireData);
          },
        ),
      ),
    );
  }

  Widget _body(BuildContext context, RideJoinPreview ride) {
    final TextTheme text = Theme.of(context).textTheme;
    final String? leader = ride.leaderName;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: <Widget>[
        Text(ride.clubName, style: text.labelLarge),
        const SizedBox(height: 4),
        Text(ride.title, style: text.headlineSmall),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: <Widget>[
              if (ride.scheduledStartAt != null)
                ListTile(
                  leading: const Icon(Icons.schedule),
                  title: Text(
                    formatRideDateTime(ride.scheduledStartAt!.toLocal()),
                  ),
                  subtitle: const Text('Berangkat'),
                ),
              if (leader != null)
                ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: Text(leader),
                  subtitle: const Text('Leader'),
                ),
              ListTile(
                leading: const Icon(Icons.groups_outlined),
                title: Text('${ride.participantCount} Rider sudah ikut'),
                subtitle: Text(_statusLabel(ride.status)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (ride.closed)
          Text(
            'Ride ini sudah selesai atau dibatalkan, jadi tidak bisa diikuti '
            'lagi.',
            style: text.bodyLarge,
          )
        else if (ride.joined) ...<Widget>[
          Text('Anda sudah ikut Ride ini.', style: text.bodyLarge),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Lihat di menu Ride'),
          ),
        ] else ...<Widget>[
          Text(
            'Setelah ikut, Anda bisa melihat rute dan briefing. Posisi Anda '
            'baru dibagikan ke rombongan saat Anda sendiri menyalakannya '
            'ketika Ride berjalan.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _joining ? null : _join,
            child: Text(_joining ? 'Bergabung…' : 'Ikut Ride ini'),
          ),
        ],
        if (_error != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }
}

String _statusLabel(RideStatus status) => switch (status) {
  RideStatus.draft => 'Masih disiapkan',
  RideStatus.published => 'Siap berangkat',
  RideStatus.active => 'Sedang berjalan',
  RideStatus.completed => 'Selesai',
  RideStatus.cancelled => 'Dibatalkan',
};

String _messageFor(RideJoinApiException error) {
  if (error.statusCode == 404) {
    return 'Kode tidak berlaku. Minta link terbaru ke Leader.';
  }
  if (error.statusCode == 409) {
    return 'Ride ini tidak menerima peserta lagi.';
  }
  return 'Belum bisa bergabung. Coba lagi.';
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 48),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(body, textAlign: TextAlign.center),
            if (action != null) ...<Widget>[
              const SizedBox(height: 16),
              FilledButton(onPressed: action, child: const Text('Coba lagi')),
            ],
          ],
        ),
      ),
    );
  }
}

/// Asks for a code or a pasted link. Returns the normalized code.
Future<String?> askJoinCode(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (BuildContext context) => const _JoinCodeDialog(),
  );
}

class _JoinCodeDialog extends StatefulWidget {
  const _JoinCodeDialog();

  @override
  State<_JoinCodeDialog> createState() => _JoinCodeDialogState();
}

class _JoinCodeDialogState extends State<_JoinCodeDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final String? code = JoinLinks.parse(_controller.text);
    if (code == null) {
      setState(
        () => _error = 'Kode terdiri dari 8 huruf/angka, contoh K7P2-QX4M.',
      );
      return;
    }
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Gabung pakai kode'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.characters,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: 'Kode atau link dari Leader',
          hintText: 'K7P2-QX4M',
          errorText: _error,
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Lanjut')),
      ],
    );
  }
}
