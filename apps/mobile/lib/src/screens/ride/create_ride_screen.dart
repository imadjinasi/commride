import 'package:flutter/material.dart';

import '../../api/account_api.dart';
import '../../api/club_ride_api.dart';
import '../../api/ride_briefing_api.dart';
import '../../api/route_planner_api.dart';
import '../../formatting/ride_dates.dart';
import '../../models/club_ride.dart';
import '../../models/route_planner.dart';
import '../../theme/commride_theme.dart';
import 'route_planner_screen.dart';

/// Buat Ride in four steps: Info → Rute → Peserta → Briefing & Terbitkan.
///
/// The Ride is saved as a Draft when step 1 is finished, so the route and
/// invitations can attach to it. Leaving early keeps that Draft; it can be
/// completed later from the Ride detail.
class CreateRideScreen extends StatefulWidget {
  const CreateRideScreen({
    required this.clubId,
    required this.clubRideApi,
    required this.onCreated,
    this.routePlannerApi,
    this.rideBriefingApi,
    this.clubOwnershipApi,
    this.currentRiderId,
    super.key,
  });

  final String clubId;
  final ClubRideApi clubRideApi;

  /// Called whenever the Ride changes (created, published) so lists refresh.
  final ValueChanged<Ride> onCreated;

  /// Without these the flow stops after step 1 (older call sites, tests).
  final RoutePlannerApi? routePlannerApi;
  final RideBriefingApi? rideBriefingApi;

  /// Lists Club members for step 3; without it invitations happen later.
  final ClubOwnershipApi? clubOwnershipApi;

  /// Excluded from the member list: the creator is already the Leader.
  final String? currentRiderId;

  @override
  State<CreateRideScreen> createState() => _CreateRideScreenState();
}

enum _Step { info, route, riders, publish }

class _CreateRideScreenState extends State<CreateRideScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _briefingController = TextEditingController();

  late DateTime _departure;
  _Step _step = _Step.info;
  bool _working = false;
  String? _errorMessage;

  Ride? _ride;
  SavedRoutePlan? _routePlan;
  Future<List<ClubMember>>? _membersFuture;
  final Map<String, RideRole> _selected = <String, RideRole>{};
  final Set<String> _invited = <String>{};

  bool get _fullFlow =>
      widget.routePlannerApi != null && widget.rideBriefingApi != null;

  @override
  void initState() {
    super.initState();
    final DateTime now = DateTime.now();
    _departure = DateTime(now.year, now.month, now.day + 1, 6);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    _briefingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_working,
      child: Scaffold(
        appBar: AppBar(title: const Text('Buat Ride')),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (_fullFlow) _StepHeader(current: _step),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  children: <Widget>[
                    ...switch (_step) {
                      _Step.info => _infoStep(context),
                      _Step.route => _routeStep(context),
                      _Step.riders => _ridersStep(context),
                      _Step.publish => _publishStep(context),
                    },
                    if (_errorMessage != null) ...<Widget>[
                      const SizedBox(height: 16),
                      Text(
                        _errorMessage!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              _BottomBar(children: _actions()),
            ],
          ),
        ),
      ),
    );
  }

  // Step 1 ------------------------------------------------------------------

  List<Widget> _infoStep(BuildContext context) {
    final Ride? ride = _ride;
    if (ride != null) {
      // Already saved as a Draft; there is no edit endpoint yet.
      return <Widget>[
        _Summary(
          icon: Icons.check_circle_outline,
          title: ride.title,
          lines: <String>[
            if (ride.scheduledStartAt != null)
              formatRideDateTime(ride.scheduledStartAt!.toLocal()),
            'Tersimpan sebagai draf.',
          ],
        ),
      ];
    }
    return <Widget>[
      TextField(
        controller: _titleController,
        textInputAction: TextInputAction.next,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          labelText: 'Nama Ride',
          hintText: 'Contoh: Sunmori Kuningan',
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: ListTile(
          leading: const Icon(Icons.calendar_month_outlined),
          title: const Text('Waktu berangkat'),
          subtitle: Text(formatRideDateTime(_departure)),
          trailing: const Icon(Icons.edit_outlined),
          onTap: _working ? null : _pickDeparture,
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _notesController,
        maxLines: 3,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          labelText: 'Catatan (opsional)',
          hintText: 'Contoh: isi bensin penuh sebelum kumpul',
        ),
      ),
    ];
  }

  Future<void> _pickDeparture() async {
    final DateTime? date = await showDatePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 730)),
      initialDate: _departure,
    );
    if (date == null || !mounted) {
      return;
    }
    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_departure),
    );
    if (time == null) {
      return;
    }
    setState(() {
      _departure = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _saveInfo() async {
    if (_ride != null) {
      _goTo(_Step.route);
      return;
    }
    final String title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _errorMessage = 'Nama Ride wajib diisi.');
      return;
    }
    await _run(() async {
      final Ride ride = await widget.clubRideApi.createRide(
        widget.clubId,
        RideInput(
          title: title,
          scheduledStartAt: _departure,
          notes: _nullable(_notesController.text),
        ),
      );
      if (!mounted) {
        return;
      }
      widget.onCreated(ride);
      if (!_fullFlow) {
        Navigator.of(context).pop();
        return;
      }
      _briefingController.text = ride.notes ?? '';
      _ride = ride;
      _goTo(_Step.route);
    }, failure: 'Ride belum dapat dibuat. Coba lagi.');
  }

  // Step 2 ------------------------------------------------------------------

  List<Widget> _routeStep(BuildContext context) {
    final SavedRoutePlan? plan = _routePlan;
    return <Widget>[
      Text(
        'Tentukan titik kumpul, tujuan, dan tempat singgah.',
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      const SizedBox(height: 16),
      if (plan == null)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: <Widget>[
                Icon(
                  Icons.map_outlined,
                  size: 40,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 12),
                const Text('Rute belum diatur.', textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _working ? null : _openRoutePlanner,
                  icon: const Icon(Icons.add_road),
                  label: const Text('Atur rute di peta'),
                ),
              ],
            ),
          ),
        )
      else ...<Widget>[
        _Summary(
          icon: Icons.route,
          title: _routeTitle(plan),
          lines: <String>[
            _distanceAndTime(plan.route),
            if (plan.stops.isNotEmpty) '${plan.stops.length} tempat singgah',
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _working ? null : _openRoutePlanner,
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Ubah rute'),
        ),
      ],
    ];
  }

  Future<void> _openRoutePlanner() async {
    final Ride? ride = _ride;
    final RoutePlannerApi? api = widget.routePlannerApi;
    if (ride == null || api == null) {
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => RoutePlannerScreen(
          rideId: ride.id,
          routePlannerApi: api,
          canEdit: true,
        ),
      ),
    );
    if (!mounted) {
      return;
    }
    await _run(() async {
      final SavedRoutePlan? plan = await api.fetchRoutePlan(ride.id);
      if (mounted) {
        setState(() => _routePlan = plan);
      }
    }, failure: 'Rute belum dapat dimuat. Coba buka lagi.');
  }

  // Step 3 ------------------------------------------------------------------

  List<Widget> _ridersStep(BuildContext context) {
    final ClubOwnershipApi? api = widget.clubOwnershipApi;
    if (api == null) {
      return const <Widget>[
        _Summary(
          icon: Icons.person_add_alt,
          title: 'Undang Rider nanti',
          lines: <String>[
            'Anda bisa mengundang Rider dari halaman Ride setelah ini.',
          ],
        ),
      ];
    }
    _membersFuture ??= api.listMembers(widget.clubId);
    return <Widget>[
      Text(
        'Centang anggota Club yang ikut. Peran bisa diganti.',
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      const SizedBox(height: 12),
      FutureBuilder<List<ClubMember>>(
        future: _membersFuture,
        builder: (BuildContext context, AsyncSnapshot<List<ClubMember>> snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snap.hasError) {
            return Card(
              child: ListTile(
                leading: const Icon(Icons.cloud_off_outlined),
                title: const Text('Daftar anggota belum dapat dimuat.'),
                trailing: TextButton(
                  onPressed: () => setState(
                    () => _membersFuture = api.listMembers(widget.clubId),
                  ),
                  child: const Text('Coba lagi'),
                ),
              ),
            );
          }
          final List<ClubMember> members = (snap.data ?? const <ClubMember>[])
              .where((ClubMember m) => m.riderId != widget.currentRiderId)
              .toList(growable: false);
          if (members.isEmpty) {
            return const _Summary(
              icon: Icons.group_add_outlined,
              title: 'Belum ada anggota lain di Club ini',
              lines: <String>['Ajak teman bergabung ke Club dulu.'],
            );
          }
          return Card(
            child: Column(
              children: members.map(_memberTile).toList(growable: false),
            ),
          );
        },
      ),
    ];
  }

  Widget _memberTile(ClubMember member) {
    final bool invited = _invited.contains(member.riderId);
    final RideRole? role = _selected[member.riderId];
    return CheckboxListTile(
      value: invited || role != null,
      onChanged: invited || _working
          ? null
          : (bool? value) => setState(() {
              if (value ?? false) {
                _selected[member.riderId] = RideRole.member;
              } else {
                _selected.remove(member.riderId);
              }
            }),
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(member.displayName),
      subtitle: Text(
        invited ? 'Sudah diundang' : member.callsign ?? 'Anggota Club',
      ),
      secondary: role == null || invited
          ? null
          : PopupMenuButton<RideRole>(
              tooltip: 'Ganti peran',
              initialValue: role,
              onSelected: (RideRole value) =>
                  setState(() => _selected[member.riderId] = value),
              itemBuilder: (BuildContext context) => _invitableRoles
                  .map(
                    (RideRole r) => PopupMenuItem<RideRole>(
                      value: r,
                      child: Text(_roleLabel(r)),
                    ),
                  )
                  .toList(growable: false),
              child: Chip(label: Text(_roleLabel(role))),
            ),
    );
  }

  Future<void> _inviteSelected() async {
    final Ride? ride = _ride;
    if (ride == null || _selected.isEmpty) {
      _goTo(_Step.publish);
      return;
    }
    await _run(() async {
      for (final MapEntry<String, RideRole> entry in Map<String, RideRole>.of(
        _selected,
      ).entries) {
        await widget.clubRideApi.inviteRideMember(
          rideId: ride.id,
          riderId: entry.key,
          role: entry.value,
        );
        _invited.add(entry.key);
        _selected.remove(entry.key);
      }
      _goTo(_Step.publish);
    }, failure: 'Sebagian undangan belum terkirim. Coba lagi.');
  }

  // Step 4 ------------------------------------------------------------------

  List<Widget> _publishStep(BuildContext context) {
    final Ride? ride = _ride;
    final SavedRoutePlan? plan = _routePlan;
    return <Widget>[
      _Summary(
        icon: Icons.event_available_outlined,
        title: ride?.title ?? '',
        lines: <String>[
          if (ride?.scheduledStartAt != null)
            formatRideDateTime(ride!.scheduledStartAt!.toLocal()),
          plan == null ? 'Rute belum diatur' : _routeTitle(plan),
          _invited.isEmpty
              ? 'Belum ada Rider yang diundang'
              : '${_invited.length} Rider diundang',
        ],
      ),
      const SizedBox(height: 16),
      if (plan != null) ...<Widget>[
        TextField(
          controller: _briefingController,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Pesan briefing untuk Rider',
            hintText: 'Contoh: kumpul 05.45, helm & jas hujan wajib',
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Setelah terbit, Rider yang diundang mendapat kabar dan bisa '
          'membaca briefing ini.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ] else
        Text(
          'Ride bisa diterbitkan setelah rute diatur. Simpan sebagai draf '
          'dulu, lalu lengkapi dari halaman Ride.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
    ];
  }

  Future<void> _publish() async {
    final Ride? ride = _ride;
    final RideBriefingApi? briefingApi = widget.rideBriefingApi;
    if (ride == null || briefingApi == null || _routePlan == null) {
      return;
    }
    await _run(() async {
      await briefingApi.publishBriefing(
        rideId: ride.id,
        notes: _nullable(_briefingController.text),
      );
      final Ride published = await widget.clubRideApi.publishRide(ride.id);
      if (!mounted) {
        return;
      }
      widget.onCreated(published);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Ride sudah terbit.')));
      Navigator.of(context).pop();
    }, failure: 'Ride belum dapat diterbitkan. Coba lagi.');
  }

  void _saveDraftAndClose() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ride tersimpan sebagai draf.')),
    );
    Navigator.of(context).pop();
  }

  // Shared ------------------------------------------------------------------

  List<Widget> _actions() {
    final bool busy = _working;
    Widget primary(String label, VoidCallback? onPressed) => FilledButton(
      onPressed: busy ? null : onPressed,
      child: Text(busy ? 'Menyimpan…' : label),
    );
    Widget secondary(String label, VoidCallback onPressed) =>
        TextButton(onPressed: busy ? null : onPressed, child: Text(label));

    if (!_fullFlow) {
      return <Widget>[primary('Buat Ride', _saveInfo)];
    }
    final bool hasRoute = _routePlan != null;
    return switch (_step) {
      _Step.info => <Widget>[primary('Lanjut ke rute', _saveInfo)],
      _Step.route => <Widget>[
        secondary(
          hasRoute ? 'Kembali' : 'Atur nanti',
          () => _goTo(hasRoute ? _Step.info : _Step.riders),
        ),
        primary('Lanjut', hasRoute ? () => _goTo(_Step.riders) : null),
      ],
      _Step.riders => <Widget>[
        secondary('Kembali', () => _goTo(_Step.route)),
        primary(
          _selected.isEmpty ? 'Lanjut' : 'Undang ${_selected.length} & lanjut',
          _inviteSelected,
        ),
      ],
      _Step.publish => <Widget>[
        secondary('Simpan draf', _saveDraftAndClose),
        primary('Terbitkan Ride', hasRoute ? _publish : null),
      ],
    };
  }

  void _goTo(_Step step) {
    setState(() {
      _step = step;
      _errorMessage = null;
    });
  }

  Future<void> _run(
    Future<void> Function() action, {
    required String failure,
  }) async {
    setState(() {
      _working = true;
      _errorMessage = null;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = failure);
      }
    } finally {
      if (mounted) {
        setState(() => _working = false);
      }
    }
  }

  String? _nullable(String value) {
    final String normalized = value.trim();
    return normalized.isEmpty ? null : normalized;
  }
}

const List<RideRole> _invitableRoles = <RideRole>[
  RideRole.member,
  RideRole.navigator,
  RideRole.sweeper,
];

String _roleLabel(RideRole role) => switch (role) {
  RideRole.member => 'Rider',
  RideRole.navigator => 'Navigator',
  RideRole.sweeper => 'Sweeper',
  RideRole.leader => 'Leader',
};

String _routeTitle(SavedRoutePlan plan) =>
    '${plan.originLabel ?? 'Titik kumpul'} → '
    '${plan.destinationLabel ?? 'Tujuan'}';

String _distanceAndTime(RouteOption route) {
  final double km = route.distanceMeters / 1000;
  final int minutes = (route.durationSeconds / 60).round();
  final String time = minutes >= 60
      ? '${minutes ~/ 60} j ${minutes % 60} m'
      : '$minutes m';
  final String distance = km >= 10
      ? '${km.round()} km'
      : '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  return '$distance · sekitar $time';
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.current});

  final _Step current;

  static const List<String> _labels = <String>[
    'Info',
    'Rute',
    'Peserta',
    'Terbitkan',
  ];

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Langkah ${current.index + 1} dari 4 · ${_labels[current.index]}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              for (int i = 0; i < 4; i += 1) ...<Widget>[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: i <= current.index
                          ? colors.primary
                          : colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.icon,
    required this.title,
    required this.lines,
  });

  final IconData icon;
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(CommRideSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  for (final String line in lines) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(line, style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Row(
          children: <Widget>[
            for (int i = 0; i < children.length; i += 1) ...<Widget>[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                flex: i == children.length - 1 ? 2 : 1,
                child: children[i],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
