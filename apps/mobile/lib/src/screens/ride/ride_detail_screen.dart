import 'package:flutter/material.dart';

import '../../formatting/ride_dates.dart';
import '../../active_ride/active_ride_runtime.dart';
import '../../api/checkpoint_api.dart';
import '../../api/club_ride_api.dart';
import '../../api/ride_briefing_api.dart';
import '../../api/ride_comms_api.dart';
import '../../api/ride_join_api.dart';
import '../../api/ride_recap_api.dart';
import '../../api/ride_sos_api.dart';
import '../../api/route_planner_api.dart';
import '../../active_ride/ride_comms_controller.dart';
import '../../active_ride/ride_sos_controller.dart';
import '../../models/club_ride.dart';
import 'active_ride_command_center_screen.dart';
import 'checkpoints_screen.dart';
import 'ride_briefing_screen.dart';
import 'ride_comms_screen.dart';
import 'ride_recap_screen.dart';
import 'ride_join_link_sheet.dart';
import 'ride_pre_start_screen.dart';
import 'ride_sos_screen.dart';
import 'route_planner_screen.dart';

class RideDetailScreen extends StatefulWidget {
  const RideDetailScreen({
    required this.item,
    required this.clubRideApi,
    required this.checkpointApi,
    required this.routePlannerApi,
    required this.rideBriefingApi,
    required this.rideCommsApi,
    required this.rideSosApi,
    this.rideRecapApi,
    this.activeRideRuntimeManager,
    this.mapsEnabled = false,
    this.navigationEnabled = false,
    this.voiceIntercomEnabled = false,
    this.rideJoinApi,
    required this.onChanged,
    super.key,
  });

  final RideListItem item;
  final ClubRideApi clubRideApi;
  final CheckpointApi checkpointApi;
  final RoutePlannerApi routePlannerApi;
  final RideBriefingApi rideBriefingApi;
  final RideCommsApi rideCommsApi;
  final RideSosApi rideSosApi;
  final RideRecapApi? rideRecapApi;
  final ActiveRideRuntimeManager? activeRideRuntimeManager;
  final bool mapsEnabled;
  final bool navigationEnabled;
  final bool voiceIntercomEnabled;

  /// Leader's "Bagikan link gabung"; hidden when null.
  final RideJoinApi? rideJoinApi;
  final VoidCallback onChanged;

  @override
  State<RideDetailScreen> createState() => _RideDetailScreenState();
}

class _RideDetailScreenState extends State<RideDetailScreen> {
  late RideListItem _item;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _item = widget.item;
  }

  @override
  Widget build(BuildContext context) {
    final Ride ride = _item.ride;
    final RideMembership? membership = _item.membership;
    final bool isLeader = membership?.role == RideRole.leader;
    final bool canManageActiveRoute =
        ride.status == RideStatus.active &&
        (membership?.role == RideRole.leader ||
            membership?.role == RideRole.navigator);
    final bool canReadRoute =
        membership != null &&
        membership.status != RideMembershipStatus.invited &&
        membership.status != RideMembershipStatus.left;
    final bool canEditRoute =
        (isLeader &&
            (ride.status == RideStatus.draft ||
                ride.status == RideStatus.published)) ||
        canManageActiveRoute;
    final bool canPublishBriefing =
        isLeader &&
        (ride.status == RideStatus.draft ||
            ride.status == RideStatus.published);
    final bool canAcknowledgeBriefing =
        ride.status == RideStatus.draft || ride.status == RideStatus.published;

    return Scaffold(
      appBar: AppBar(title: Text(ride.title)),
      body: SafeArea(
        minimum: const EdgeInsets.all(20),
        child: ListView(
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                Chip(label: Text(ride.status.label)),
                if (membership != null)
                  Chip(label: Text(membership.role.label)),
              ],
            ),
            if (ride.scheduledStartAt != null) ...<Widget>[
              const SizedBox(height: 18),
              Text('Berangkat', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 4),
              Text(_formatDateTime(ride.scheduledStartAt!.toLocal())),
            ],
            if (ride.notes != null) ...<Widget>[
              const SizedBox(height: 18),
              Text('Catatan', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 4),
              Text(ride.notes!),
            ],
            const SizedBox(height: 28),
            Text('Aksi utama', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            if (membership == null ||
                membership.status == RideMembershipStatus.left)
              const _NotParticipantNotice()
            else if (membership.status == RideMembershipStatus.invited)
              FilledButton.icon(
                onPressed: _working ? null : _joinRide,
                icon: const Icon(Icons.group_add_outlined),
                label: const Text('Gabung Ride'),
              )
            else if (ride.status == RideStatus.active &&
                widget.activeRideRuntimeManager != null)
              FilledButton.icon(
                onPressed: _working ? null : _openActiveRide,
                icon: const Icon(Icons.navigation),
                label: const Text('Buka Ride berjalan'),
              )
            else if (ride.status == RideStatus.completed &&
                widget.rideRecapApi != null)
              FilledButton.icon(
                onPressed: _working ? null : _openRecap,
                icon: const Icon(Icons.summarize_outlined),
                label: const Text('Lihat ringkasan Ride'),
              )
            else if (isLeader && ride.status == RideStatus.draft)
              FilledButton.icon(
                onPressed: _working ? null : _publishRide,
                icon: const Icon(Icons.publish_outlined),
                label: const Text('Terbitkan Ride'),
              )
            else if (isLeader && ride.status == RideStatus.published)
              FilledButton.icon(
                onPressed: _working ? null : _startRide,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Mulai Ride'),
              )
            else
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Tidak ada tindakan utama yang diperlukan saat ini.',
                  ),
                ),
              ),
            if (ride.status == RideStatus.active &&
                widget.activeRideRuntimeManager == null) ...<Widget>[
              const SizedBox(height: 10),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(Icons.info_outline),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Fitur riding belum tersedia di versi aplikasi ini.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (canReadRoute) ...<Widget>[
              const SizedBox(height: 28),
              Text(
                'Rencana & koordinasi',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: <Widget>[
                    ListTile(
                      leading: const Icon(Icons.map_outlined),
                      title: Text(
                        canEditRoute
                            ? ride.status == RideStatus.active
                                  ? 'Ubah rute'
                                  : 'Susun rute'
                            : 'Lihat rute',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _working
                          ? null
                          : () => _openRoutePlanner(canEdit: canEditRoute),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.fact_check_outlined),
                      title: const Text('Briefing Ride'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _working
                          ? null
                          : () => _openBriefing(
                              canPublish: canPublishBriefing,
                              canAcknowledge: canAcknowledgeBriefing,
                            ),
                    ),
                    if (ride.status == RideStatus.active ||
                        ride.status == RideStatus.completed) ...<Widget>[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.flag_outlined),
                        title: const Text('Checkpoint'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _working ? null : _openCheckpoints,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.forum_outlined),
                        title: const Text('Komunikasi'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _working ? null : _openComms,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.sos_outlined,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        title: const Text('Detail SOS'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _working ? null : _openSos,
                      ),
                    ],
                    if (isLeader) ...<Widget>[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.person_add_alt_1_outlined),
                        title: const Text('Undang Rider'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _working ? null : _inviteRider,
                      ),
                      if (widget.rideJoinApi != null &&
                          ride.status != RideStatus.completed &&
                          ride.status != RideStatus.cancelled) ...<Widget>[
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.qr_code_2),
                          title: const Text('Bagikan link gabung'),
                          subtitle: const Text('Untuk grup WhatsApp'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => showRideJoinLinkSheet(
                            context,
                            rideId: ride.id,
                            rideTitle: ride.title,
                            api: widget.rideJoinApi!,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
            if (isLeader &&
                (ride.status == RideStatus.active ||
                    ride.status == RideStatus.draft ||
                    ride.status == RideStatus.published)) ...<Widget>[
              const SizedBox(height: 32),
              Text(
                'Tindakan Ride',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Tindakan berikut mengubah status Ride untuk seluruh rombongan.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 10),
              if (ride.status == RideStatus.active)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  ),
                  onPressed: _working ? null : _confirmEndRide,
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: const Text('Akhiri Ride'),
                ),
              if (ride.status == RideStatus.draft ||
                  ride.status == RideStatus.published)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                    side: BorderSide(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  onPressed: _working ? null : _confirmCancelRide,
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Batalkan Ride'),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openActiveRide() async {
    final ActiveRideRuntimeManager? runtimeManager =
        widget.activeRideRuntimeManager;
    final RideMembership? membership = _item.membership;
    if (runtimeManager == null ||
        membership == null ||
        _item.ride.status != RideStatus.active) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => ActiveRideCommandCenterScreen(
          ride: _item.ride,
          membership: membership,
          runtimeManager: runtimeManager,
          routePlannerApi: widget.routePlannerApi,
          rideCommsApi: widget.rideCommsApi,
          rideSosApi: widget.rideSosApi,
          mapsEnabled: widget.mapsEnabled,
          navigationEnabled: widget.navigationEnabled,
          voiceIntercomEnabled: widget.voiceIntercomEnabled,
        ),
      ),
    );
  }

  Future<void> _openRecap() async {
    final RideRecapApi? rideRecapApi = widget.rideRecapApi;
    if (rideRecapApi == null || _item.ride.status != RideStatus.completed) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            RideRecapScreen(rideId: _item.ride.id, rideRecapApi: rideRecapApi),
      ),
    );
  }

  Future<void> _openComms() async {
    final RideMembership? membership = _item.membership;
    if (membership == null ||
        membership.status == RideMembershipStatus.invited ||
        membership.status == RideMembershipStatus.left) {
      return;
    }

    final RideCommsController controller = RideCommsController(
      rideId: _item.ride.id,
      api: widget.rideCommsApi,
      readOnly: _item.ride.status == RideStatus.completed,
    );

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => RideCommsScreen(
          ride: _item.ride,
          membership: membership,
          controller: controller,
        ),
      ),
    );
  }

  Future<void> _openSos() async {
    final RideMembership? membership = _item.membership;
    if (membership == null ||
        membership.status == RideMembershipStatus.invited ||
        membership.status == RideMembershipStatus.left) {
      return;
    }

    final RideSosController controller = RideSosController(
      rideId: _item.ride.id,
      api: widget.rideSosApi,
      readOnly: _item.ride.status == RideStatus.completed,
    );

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => RideSosScreen(
          ride: _item.ride,
          membership: membership,
          controller: controller,
        ),
      ),
    );
  }

  Future<void> _openCheckpoints() async {
    final RideMembership? membership = _item.membership;
    if (membership == null) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => CheckpointsScreen(
          ride: _item.ride,
          membership: membership,
          checkpointApi: widget.checkpointApi,
        ),
      ),
    );
  }

  Future<void> _openRoutePlanner({required bool canEdit}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => RoutePlannerScreen(
          rideId: _item.ride.id,
          routePlannerApi: widget.routePlannerApi,
          canEdit: canEdit,
        ),
      ),
    );
  }

  Future<void> _openBriefing({
    required bool canPublish,
    required bool canAcknowledge,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => RideBriefingScreen(
          ride: _item.ride,
          rideBriefingApi: widget.rideBriefingApi,
          routePlannerApi: widget.routePlannerApi,
          canPublish: canPublish,
          canAcknowledge: canAcknowledge,
        ),
      ),
    );
  }

  Future<void> _joinRide() async {
    await _run(() async {
      await widget.clubRideApi.joinRide(_item.ride.id);
      final RideMembership? membership = _item.membership;
      if (membership != null) {
        _item = RideListItem(
          ride: _item.ride,
          membership: RideMembership(
            rideId: membership.rideId,
            riderId: membership.riderId,
            role: membership.role,
            status: RideMembershipStatus.joined,
          ),
        );
      }
    });
  }

  Future<void> _publishRide() {
    return _transition(widget.clubRideApi.publishRide);
  }

  Future<void> _startRide() async {
    final bool? confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) => RidePreStartScreen(
          ride: _item.ride,
          rideBriefingApi: widget.rideBriefingApi,
        ),
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    await _transition(widget.clubRideApi.startRide);
    if (!mounted || _item.ride.status != RideStatus.active) {
      return;
    }

    await _openActiveRide();
  }

  Future<void> _confirmEndRide() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Akhiri Ride?'),
        content: const Text(
          'Berbagi lokasi dihentikan untuk Ride ini dan ringkasan mulai disiapkan. '
          'Pastikan kondisi rombongan sudah aman.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Akhiri Ride'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _endRide();
    }
  }

  Future<void> _endRide() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('End Ride?'),
        content: const Text(
          'Ride akan ditandai selesai dan berbagi lokasi akan '
          'dihentikan. Pastikan rombongan memang sudah selesai.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('End Ride'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    final String rideId = _item.ride.id;
    await _run(() async {
      final Ride updated = await widget.clubRideApi.endRide(rideId);
      await widget.activeRideRuntimeManager?.stopForRideEnd(rideId);
      _item = RideListItem(ride: updated, membership: _item.membership);
    });
  }

  Future<void> _confirmCancelRide() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Batalkan Ride?'),
          content: const Text(
            'Ride yang belum dimulai akan ditandai dibatalkan. '
            'Ride yang sudah aktif harus diakhiri dengan Akhiri Ride.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Batalkan Ride'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await _transition(widget.clubRideApi.cancelRide);
    }
  }

  Future<void> _transition(Future<Ride> Function(String) action) async {
    await _run(() async {
      final Ride updated = await action(_item.ride.id);
      _item = RideListItem(ride: updated, membership: _item.membership);
    });
  }

  Future<void> _inviteRider() async {
    final _RideInviteInput? input = await showDialog<_RideInviteInput>(
      context: context,
      builder: (BuildContext context) => const _RideInviteDialog(),
    );

    if (input == null) {
      return;
    }

    await _run(() async {
      await widget.clubRideApi.inviteRideMember(
        rideId: _item.ride.id,
        riderId: input.riderId,
        role: input.role,
      );
    }, successMessage: 'Undangan Ride dikirim.');
  }

  Future<void> _run(
    Future<void> Function() operation, {
    String? successMessage,
  }) async {
    setState(() {
      _working = true;
    });

    try {
      await operation();
      if (!mounted) {
        return;
      }

      widget.onChanged();
      if (successMessage != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(successMessage)));
      }
      setState(() {});
    } catch (error) {
      if (!mounted) {
        return;
      }

      if (error is ClubRideApiException &&
          error.code == 'active_sos_requires_resolution') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Ride belum dapat diakhiri karena masih ada SOS aktif. '
              'Batalkan atau tandai selesai SOS terlebih dahulu.',
            ),
            action: SnackBarAction(label: 'Buka SOS', onPressed: _openSos),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Aksi belum dapat diselesaikan.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _working = false;
        });
      }
    }
  }
}

class _RideInviteInput {
  const _RideInviteInput(this.riderId, this.role);

  final String riderId;
  final RideRole role;
}

class _RideInviteDialog extends StatefulWidget {
  const _RideInviteDialog();

  @override
  State<_RideInviteDialog> createState() => _RideInviteDialogState();
}

class _RideInviteDialogState extends State<_RideInviteDialog> {
  final TextEditingController _riderIdController = TextEditingController();
  RideRole _role = RideRole.member;

  @override
  void dispose() {
    _riderIdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const List<RideRole> roles = <RideRole>[
      RideRole.member,
      RideRole.sweeper,
      RideRole.navigator,
    ];

    return AlertDialog(
      title: const Text('Undang Rider'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TextField(
            controller: _riderIdController,
            decoration: const InputDecoration(
              labelText: 'Username atau Rider ID',
              hintText: '@budi',
              helperText: 'Lihat di Profile Rider yang diundang.',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<RideRole>(
            initialValue: _role,
            decoration: const InputDecoration(
              labelText: 'Role',
              border: OutlineInputBorder(),
            ),
            items: roles
                .map(
                  (RideRole role) => DropdownMenuItem<RideRole>(
                    value: role,
                    child: Text(role.label),
                  ),
                )
                .toList(growable: false),
            onChanged: (RideRole? value) {
              if (value != null) {
                setState(() {
                  _role = value;
                });
              }
            },
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            final String riderId = _riderIdController.text.trim();
            if (riderId.isEmpty) {
              return;
            }
            Navigator.of(context).pop(_RideInviteInput(riderId, _role));
          },
          child: const Text('Undang'),
        ),
      ],
    );
  }
}

String _formatDateTime(DateTime value) => formatRideDateTime(value);

/// Club members can see a Club's Rides, but only participants can open them.
/// Say so instead of offering actions that cannot work.
class _NotParticipantNotice extends StatelessWidget {
  const _NotParticipantNotice();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.info_outline),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Anda belum terdaftar di Ride ini',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Minta Leader mengundang Anda ke Ride ini. Bagikan Rider ID '
              'Anda dari Profil → Username.',
            ),
          ],
        ),
      ),
    );
  }
}
