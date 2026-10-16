import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../api/account_api.dart';
import '../../api/rider_profile_api.dart';
import '../../api/vehicle_api.dart';
import '../../auth/auth_gateway.dart';
import '../../models/rider_profile.dart';
import '../../models/username.dart';
import '../../models/vehicle_profile.dart';
import '../../theme/appearance.dart';
import '../../theme/commride_theme.dart';
import '../../push/ride_push_controller.dart';
import '../../push/ride_push_messaging.dart';
import '../../widgets/privacy_policy_link.dart';
import 'delete_account_screen.dart';
import 'vehicle_editor_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    required this.riderProfile,
    this.riderProfileApi,
    required this.vehicleApi,
    required this.authGateway,
    this.accountEmail,
    this.accountDeletionApi,
    this.clubOwnershipApi,
    this.ridePushController,
    super.key,
  });

  final RiderProfile riderProfile;
  final RiderProfileApi? riderProfileApi;
  final VehicleApi vehicleApi;
  final AuthGateway authGateway;
  final String? accountEmail;
  final AccountDeletionApi? accountDeletionApi;
  final ClubOwnershipApi? clubOwnershipApi;
  final RidePushController? ridePushController;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<List<VehicleProfile>> _vehiclesFuture;
  late RiderProfile _profile = widget.riderProfile;

  @override
  void initState() {
    super.initState();
    _reloadVehicles();
  }

  @override
  Widget build(BuildContext context) {
    final RiderProfile profile = _profile;

    return CustomScrollView(
      slivers: <Widget>[
        const SliverToBoxAdapter(child: SizedBox(height: CommRideSpacing.sm)),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          sliver: SliverList.list(
            children: <Widget>[
              Text(
                profile.displayName,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (profile.callsign != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  profile.callsign!,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
              if (profile.homeArea != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  profile.homeArea!,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              if (widget.accountEmail != null) ...<Widget>[
                const SizedBox(height: 12),
                Row(
                  key: const ValueKey<String>('profile-account-email'),
                  children: <Widget>[
                    const Icon(Icons.mail_outline, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Masuk sebagai ${widget.accountEmail!}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              _HandleCard(
                profile: profile,
                onEditUsername: widget.riderProfileApi == null
                    ? null
                    : _editUsername,
              ),
              const SizedBox(height: 28),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Kendaraan',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _openAddVehicle,
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FutureBuilder<List<VehicleProfile>>(
                future: _vehiclesFuture,
                builder:
                    (
                      BuildContext context,
                      AsyncSnapshot<List<VehicleProfile>> snapshot,
                    ) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }

                      if (snapshot.hasError) {
                        return _VehicleLoadError(onRetry: _refreshVehicles);
                      }

                      final List<VehicleProfile> vehicles =
                          snapshot.data ?? const <VehicleProfile>[];

                      if (vehicles.isEmpty) {
                        return const _EmptyVehicles();
                      }

                      return Column(
                        children: vehicles
                            .map((VehicleProfile vehicle) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _VehicleCard(
                                  vehicle: vehicle,
                                  onEdit: () => _openEditVehicle(vehicle),
                                  onDelete: () => _deleteVehicle(vehicle),
                                ),
                              );
                            })
                            .toList(growable: false),
                      );
                    },
              ),
              const SizedBox(height: 24),
              if (widget.ridePushController != null) ...<Widget>[
                _RideNotificationCard(controller: widget.ridePushController!),
                const SizedBox(height: 24),
              ],
              const _AppearanceCard(),
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _signOut,
                icon: const Icon(Icons.logout),
                label: const Text('Keluar'),
              ),
              const SizedBox(height: 8),
              const Align(child: PrivacyPolicyLink()),
              if (widget.accountDeletionApi != null) ...<Widget>[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _openDeleteAccount,
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  icon: const Icon(Icons.delete_forever_outlined),
                  label: const Text('Hapus akun'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openDeleteAccount() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => DeleteAccountScreen(
          riderId: widget.riderProfile.id,
          accountDeletionApi: widget.accountDeletionApi!,
          clubOwnershipApi: widget.clubOwnershipApi,
          authGateway: widget.authGateway,
        ),
      ),
    );
  }

  Future<void> _editUsername() async {
    final RiderProfileApi api = widget.riderProfileApi!;
    final RiderProfile? updated = await showDialog<RiderProfile>(
      context: context,
      builder: (BuildContext context) =>
          _UsernameDialog(profile: _profile, api: api),
    );
    if (updated != null && mounted) {
      setState(() => _profile = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Username @${updated.username} tersimpan.')),
      );
    }
  }

  Future<void> _signOut() async {
    await widget.ridePushController?.unregisterBestEffort();
    await widget.authGateway.signOut();
  }

  void _reloadVehicles() {
    _vehiclesFuture = widget.vehicleApi.listVehicles();
  }

  void _refreshVehicles() {
    setState(_reloadVehicles);
  }

  Future<void> _openAddVehicle() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return VehicleEditorScreen(
            vehicleApi: widget.vehicleApi,
            onSaved: (_) => _refreshVehicles(),
          );
        },
      ),
    );
  }

  Future<void> _openEditVehicle(VehicleProfile vehicle) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return VehicleEditorScreen(
            vehicleApi: widget.vehicleApi,
            vehicle: vehicle,
            onSaved: (_) => _refreshVehicles(),
          );
        },
      ),
    );
  }

  Future<void> _deleteVehicle(VehicleProfile vehicle) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Hapus kendaraan?'),
          content: Text(
            '${vehicle.displayName} akan dihapus dari profil Rider Anda.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    try {
      await widget.vehicleApi.deleteVehicle(vehicle.id);
      if (mounted) {
        _refreshVehicles();
      }
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kendaraan belum dapat dihapus.')),
      );
    }
  }
}

class _RideNotificationCard extends StatelessWidget {
  const _RideNotificationCard({required this.controller});

  final RidePushController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? child) {
        final RidePushState state = controller.state;
        final String status = switch (state.permission) {
          RidePushPermission.authorized || RidePushPermission.provisional
              when state.registered =>
            'Aktif untuk alert penting di perangkat.',
          RidePushPermission.authorized || RidePushPermission.provisional =>
            'Izin aktif, tetapi perangkat belum terdaftar.',
          RidePushPermission.denied =>
            'Izin notifikasi ditolak pada perangkat ini.',
          RidePushPermission.notDetermined =>
            'Belum diaktifkan. CommRide tidak meminta izin otomatis.',
        };

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(Icons.notifications_outlined),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Notifikasi perangkat',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(status),
                if (state.latestError != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    state.latestError!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (!state.registered) ...<Widget>[
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: state.working ? null : controller.enable,
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: Text(
                      state.working
                          ? 'Mengaktifkan…'
                          : 'Aktifkan notifikasi perangkat',
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({
    required this.vehicle,
    required this.onEdit,
    required this.onDelete,
  });

  final VehicleProfile vehicle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final List<String> details = <String>[
      vehicle.kind.label,
      if (vehicle.fuelType != null) vehicle.fuelType!,
      if (vehicle.safeRangeKm != null) 'Safe range ${vehicle.safeRangeKm} km',
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Row(
          children: <Widget>[
            const Icon(Icons.two_wheeler_outlined),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    vehicle.displayName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    details.join(' · '),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Edit kendaraan',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Hapus kendaraan',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyVehicles extends StatelessWidget {
  const _EmptyVehicles();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Text(
          'Belum ada kendaraan. Tambahkan kendaraan agar Ride nanti dapat '
          'menggunakan informasi jenis kendaraan dan jarak aman BBM.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    );
  }
}

class _VehicleLoadError extends StatelessWidget {
  const _VehicleLoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Daftar kendaraan belum dapat dimuat.'),
            const SizedBox(height: 8),
            TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}

/// The handle friends use to invite this Rider, with the Rider ID as a
/// fallback for older invitations.
class _HandleCard extends StatelessWidget {
  const _HandleCard({required this.profile, required this.onEditUsername});

  final RiderProfile profile;
  final Future<void> Function()? onEditUsername;

  @override
  Widget build(BuildContext context) {
    final String? username = profile.username;
    final TextTheme text = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.alternate_email),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    username == null ? 'Belum punya username' : '@$username',
                    key: const ValueKey<String>('profile-username'),
                    style: text.titleLarge,
                  ),
                ),
                if (username != null)
                  IconButton(
                    tooltip: 'Salin username',
                    onPressed: () => _copy(context, '@$username', 'Username'),
                    icon: const Icon(Icons.copy_outlined),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              username == null
                  ? 'Buat username supaya teman mudah mengundang Anda.'
                  : 'Bagikan username ini agar Anda dapat diundang ke Club '
                        'atau Ride.',
              style: text.bodySmall,
            ),
            if (onEditUsername != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => onEditUsername!(),
                  child: Text(
                    username == null ? 'Buat username' : 'Ubah username',
                  ),
                ),
              ),
            const Divider(),
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Rider ID', style: text.labelMedium),
                      SelectableText(
                        profile.id,
                        key: const ValueKey<String>('profile-rider-id'),
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Salin Rider ID',
                  onPressed: () => _copy(context, profile.id, 'Rider ID'),
                  icon: const Icon(Icons.copy_outlined, size: 20),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _copy(BuildContext context, String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$label disalin.')));
    }
  }
}

class _UsernameDialog extends StatefulWidget {
  const _UsernameDialog({required this.profile, required this.api});

  final RiderProfile profile;
  final RiderProfileApi api;

  @override
  State<_UsernameDialog> createState() => _UsernameDialogState();
}

class _UsernameDialogState extends State<_UsernameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.profile.username ?? '',
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Username'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        autocorrect: false,
        decoration: InputDecoration(
          prefixText: '@',
          helperText: usernameRules,
          helperMaxLines: 2,
          errorText: _error,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Menyimpan…' : 'Simpan'),
        ),
      ],
    );
  }

  Future<void> _save() async {
    final String? username = normalizeUsername(_controller.text);
    if (username == null) {
      setState(() => _error = 'Belum valid. $usernameRules');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final RiderProfile updated = await widget.api.saveProfile(
        RiderProfileInput(
          displayName: widget.profile.displayName,
          callsign: widget.profile.callsign,
          homeArea: widget.profile.homeArea,
          username: username,
        ),
      );
      if (mounted) Navigator.of(context).pop(updated);
    } on RiderProfileApiException catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error.code == 'username_taken'
              ? '@$username sudah dipakai. Coba yang lain.'
              : 'Belum dapat disimpan. Coba lagi.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Belum dapat disimpan. Periksa koneksi.';
        });
      }
    }
  }
}

/// Terang / Gelap / Ikut HP. Hidden when no controller is provided (tests).
class _AppearanceCard extends StatelessWidget {
  const _AppearanceCard();

  @override
  Widget build(BuildContext context) {
    final AppearanceController? appearance = AppearanceScope.maybeOf(context);
    if (appearance == null) {
      return const SizedBox.shrink();
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Tampilan', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const <ButtonSegment<ThemeMode>>[
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto_outlined),
                  label: Text('Ikut HP'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Terang'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Gelap'),
                ),
              ],
              selected: <ThemeMode>{appearance.mode},
              onSelectionChanged: (Set<ThemeMode> selection) =>
                  appearance.setMode(selection.first),
            ),
          ],
        ),
      ),
    );
  }
}
