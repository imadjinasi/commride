import 'dart:async';

import 'package:flutter/material.dart';

import '../active_ride/active_ride_runtime.dart';
import '../api/checkpoint_api.dart';
import '../api/club_ride_api.dart';
import '../api/account_api.dart';
import '../api/ride_join_api.dart';
import '../api/notification_api.dart';
import '../api/push_token_api.dart';
import '../api/rider_profile_api.dart';
import '../api/ride_briefing_api.dart';
import '../api/ride_comms_api.dart';
import '../api/ride_recap_api.dart';
import '../api/ride_sos_api.dart';
import '../api/route_planner_api.dart';
import '../api/vehicle_api.dart';
import '../auth/auth_gateway.dart';
import '../config/app_config.dart';
import '../models/club_ride.dart';
import '../models/rider_profile.dart';
import '../push/ride_push_controller.dart';
import '../push/ride_push_messaging.dart';
import '../screens/clubs/club_detail_screen.dart';
import '../screens/clubs/clubs_screen.dart';
import '../screens/home/home_screen.dart';
import '../models/rider_notification.dart';
import '../screens/notifications/notification_center_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../ride_join/join_links.dart';
import '../screens/ride/join_ride_screen.dart';
import '../screens/ride/ride_detail_screen.dart';
import '../screens/ride/ride_screen.dart';
import '../widgets/commride_brand.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    required this.config,
    required this.riderProfile,
    this.riderProfileApi,
    required this.vehicleApi,
    required this.clubRideApi,
    required this.checkpointApi,
    required this.routePlannerApi,
    required this.rideBriefingApi,
    required this.rideCommsApi,
    required this.rideSosApi,
    this.rideRecapApi,
    this.notificationApi,
    this.accountDeletionApi,
    this.clubOwnershipApi,
    this.rideJoinApi,
    this.incomingLinks,
    required this.authGateway,
    this.accountEmail,
    this.pushTokenApi,
    this.pushMessaging,
    this.pushPlatform,
    super.key,
  });

  final AppConfig config;
  final RiderProfile riderProfile;
  final RiderProfileApi? riderProfileApi;
  final VehicleApi vehicleApi;
  final ClubRideApi clubRideApi;
  final CheckpointApi checkpointApi;
  final RoutePlannerApi routePlannerApi;
  final RideBriefingApi rideBriefingApi;
  final RideCommsApi rideCommsApi;
  final RideSosApi rideSosApi;
  final RideRecapApi? rideRecapApi;
  final NotificationApi? notificationApi;
  final AccountDeletionApi? accountDeletionApi;
  final ClubOwnershipApi? clubOwnershipApi;
  final RideJoinApi? rideJoinApi;

  /// Shared Ride links opened from outside the app (commride://gabung/…).
  final Stream<Uri>? incomingLinks;
  final AuthGateway authGateway;

  /// Email of the signed-in account, shown on Profile so the Rider can see
  /// which account they are using.
  final String? accountEmail;
  final PushTokenApi? pushTokenApi;
  final RidePushMessaging? pushMessaging;
  final RidePushPlatform? pushPlatform;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  ActiveRideRuntimeManager? _activeRideRuntimeManager;
  RidePushController? _ridePushController;
  String? _shownForegroundNotificationId;
  StreamSubscription<Uri>? _incomingLinks;

  /// Bumped after joining a Ride so the Ride tab reloads.
  int _rideTabVersion = 0;

  @override
  void initState() {
    super.initState();
    _incomingLinks = widget.incomingLinks?.listen(_onIncomingLink);
    final Uri? apiBaseUrl = widget.config.apiBaseUrl;
    if (apiBaseUrl != null) {
      _activeRideRuntimeManager = ActiveRideRuntimeManager(
        apiBaseUrl: apiBaseUrl,
        authGateway: widget.authGateway,
      );
    }

    final PushTokenApi? pushTokenApi = widget.pushTokenApi;
    final RidePushMessaging? pushMessaging = widget.pushMessaging;
    final RidePushPlatform? pushPlatform = widget.pushPlatform;
    if (pushTokenApi != null && pushMessaging != null && pushPlatform != null) {
      final RidePushController controller = RidePushController(
        tokenApi: pushTokenApi,
        messaging: pushMessaging,
        platform: pushPlatform,
      );
      _ridePushController = controller;
      controller.addListener(_onPushStateChanged);
      unawaited(controller.start());
    }
  }

  @override
  void dispose() {
    unawaited(_incomingLinks?.cancel());
    _ridePushController?.removeListener(_onPushStateChanged);
    _ridePushController?.dispose();
    _activeRideRuntimeManager?.dispose();
    super.dispose();
  }

  /// A shared join link opens the Ride tab with the join preview on top.
  Future<void> _onIncomingLink(Uri uri) async {
    final RideJoinApi? api = widget.rideJoinApi;
    final String? code = JoinLinks.fromUri(uri);
    if (api == null || code == null || !mounted) {
      return;
    }
    setState(() => _selectedIndex = 1);
    final bool? joined = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) => JoinRideScreen(code: code, api: api),
      ),
    );
    if ((joined ?? false) && mounted) {
      setState(() => _rideTabVersion += 1);
    }
  }

  void _onPushStateChanged() {
    final RidePushController? controller = _ridePushController;
    if (controller == null || !mounted) {
      return;
    }
    final RidePushState state = controller.state;
    final RideNotificationEntry? notification = state.notifications.isEmpty
        ? null
        : state.notifications.first;
    if (notification == null ||
        notification.id == _shownForegroundNotificationId) {
      return;
    }
    _shownForegroundNotificationId = notification.id;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(notification.message.displayText),
          action: SnackBarAction(
            label: 'Buka',
            onPressed: () {
              unawaited(_openNotification(notification));
            },
          ),
        ),
      );
    });
  }

  // The persistent inbox is the notification history; OS push is only a
  // delivery channel and is not required to see past notifications.
  Future<void> _openNotifications() async {
    final NotificationApi? notificationApi = widget.notificationApi;
    if (notificationApi == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Notifikasi belum tersedia pada konfigurasi ini.'),
        ),
      );
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => NotificationCenterScreen(
          notificationApi: notificationApi,
          onOpen: _openInboxNotification,
        ),
      ),
    );
  }

  Future<void> _openInboxNotification(RiderNotification notification) {
    return _openNotificationTarget(
      rideId: notification.rideId,
      clubId: notification.clubId,
    );
  }

  Future<void> _openNotification(RideNotificationEntry notification) async {
    _ridePushController?.markNotificationRead(notification.id);
    _ridePushController?.clearForegroundPush();
    await _openNotificationTarget(
      rideId: notification.rideId,
      clubId: notification.clubId,
    );
  }

  Future<void> _openNotificationTarget({
    required String? rideId,
    required String? clubId,
  }) async {
    final NavigatorState navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      await Future<void>.delayed(Duration.zero);
    }

    if (rideId != null) {
      final RideListItem? ride = await _findRide(rideId);
      if (!mounted) {
        return;
      }
      if (ride != null) {
        await _openRide(ride);
        return;
      }
    }

    if (clubId != null) {
      final List<ClubListItem> clubs = await widget.clubRideApi.listClubs();
      if (!mounted) {
        return;
      }
      for (final ClubListItem club in clubs) {
        if (club.club.id == clubId) {
          await _openClub(club);
          return;
        }
      }
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tujuan notifikasi belum dapat dibuka.')),
      );
    }
  }

  Future<RideListItem?> _findRide(String rideId) async {
    final List<ClubListItem> clubs = await widget.clubRideApi.listClubs();
    for (final ClubListItem club in clubs) {
      if (club.membership.status != ClubMembershipStatus.active) {
        continue;
      }
      try {
        final List<RideListItem> rides = await widget.clubRideApi.listRides(
          club.club.id,
        );
        for (final RideListItem item in rides) {
          if (item.ride.id == rideId) {
            return item;
          }
        }
      } catch (_) {
        // Continue through other accessible Clubs.
      }
    }
    return null;
  }

  Future<void> _openRide(RideListItem item) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => RideDetailScreen(
          item: item,
          clubRideApi: widget.clubRideApi,
          checkpointApi: widget.checkpointApi,
          routePlannerApi: widget.routePlannerApi,
          rideBriefingApi: widget.rideBriefingApi,
          rideCommsApi: widget.rideCommsApi,
          rideSosApi: widget.rideSosApi,
          rideRecapApi: widget.rideRecapApi,
          activeRideRuntimeManager: _activeRideRuntimeManager,
          mapsEnabled: widget.config.mapsEnabled,
          navigationEnabled: widget.config.navigationEnabled,
          voiceIntercomEnabled: widget.config.voiceIntercomEnabled,
          rideJoinApi: widget.rideJoinApi,
          onChanged: () => setState(() {}),
        ),
      ),
    );
  }

  Future<void> _openClub(ClubListItem item) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => ClubDetailScreen(
          item: item,
          notificationApi: widget.notificationApi,
          clubOwnershipApi: widget.clubOwnershipApi,
          rideJoinApi: widget.rideJoinApi,
          clubRideApi: widget.clubRideApi,
          checkpointApi: widget.checkpointApi,
          routePlannerApi: widget.routePlannerApi,
          rideBriefingApi: widget.rideBriefingApi,
          rideCommsApi: widget.rideCommsApi,
          rideSosApi: widget.rideSosApi,
          rideRecapApi: widget.rideRecapApi,
          activeRideRuntimeManager: _activeRideRuntimeManager,
          mapsEnabled: widget.config.mapsEnabled,
          navigationEnabled: widget.config.navigationEnabled,
          voiceIntercomEnabled: widget.config.voiceIntercomEnabled,
          onChanged: () => setState(() {}),
        ),
      ),
    );
  }

  /// Beranda shows the brand; other tabs show where the Rider is.
  static const List<String?> _tabTitles = <String?>[
    null,
    'Ride',
    'Club',
    'Profil',
  ];

  @override
  Widget build(BuildContext context) {
    final List<Widget> destinations = <Widget>[
      HomeScreen(
        clubRideApi: widget.clubRideApi,
        onOpenRide: _openRide,
        onOpenClub: _openClub,
      ),
      RideScreen(
        key: ValueKey<int>(_rideTabVersion),
        clubRideApi: widget.clubRideApi,
        checkpointApi: widget.checkpointApi,
        routePlannerApi: widget.routePlannerApi,
        rideBriefingApi: widget.rideBriefingApi,
        rideCommsApi: widget.rideCommsApi,
        rideSosApi: widget.rideSosApi,
        rideRecapApi: widget.rideRecapApi,
        activeRideRuntimeManager: _activeRideRuntimeManager,
        clubOwnershipApi: widget.clubOwnershipApi,
        rideJoinApi: widget.rideJoinApi,
        mapsEnabled: widget.config.mapsEnabled,
        navigationEnabled: widget.config.navigationEnabled,
        voiceIntercomEnabled: widget.config.voiceIntercomEnabled,
      ),
      ClubsScreen(
        clubRideApi: widget.clubRideApi,
        checkpointApi: widget.checkpointApi,
        routePlannerApi: widget.routePlannerApi,
        rideBriefingApi: widget.rideBriefingApi,
        rideCommsApi: widget.rideCommsApi,
        rideSosApi: widget.rideSosApi,
        rideRecapApi: widget.rideRecapApi,
        notificationApi: widget.notificationApi,
        clubOwnershipApi: widget.clubOwnershipApi,
        rideJoinApi: widget.rideJoinApi,
        activeRideRuntimeManager: _activeRideRuntimeManager,
        mapsEnabled: widget.config.mapsEnabled,
        navigationEnabled: widget.config.navigationEnabled,
        voiceIntercomEnabled: widget.config.voiceIntercomEnabled,
      ),
      ProfileScreen(
        riderProfile: widget.riderProfile,
        riderProfileApi: widget.riderProfileApi,
        vehicleApi: widget.vehicleApi,
        authGateway: widget.authGateway,
        accountEmail: widget.accountEmail,
        accountDeletionApi: widget.accountDeletionApi,
        clubOwnershipApi: widget.clubOwnershipApi,
        ridePushController: _ridePushController,
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _MainAppBrandHeader(
              title: _tabTitles[_selectedIndex],
              onOpenNotifications: _openNotifications,
            ),
            Expanded(
              child: IndexedStack(
                index: _selectedIndex,
                children: destinations,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (int index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route),
            label: 'Ride',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups),
            label: 'Club',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class _MainAppBrandHeader extends StatelessWidget {
  const _MainAppBrandHeader({
    required this.title,
    required this.onOpenNotifications,
  });

  /// Null on Beranda, where the CommRide brand is shown instead.
  final String? title;
  final Future<void> Function() onOpenNotifications;

  @override
  Widget build(BuildContext context) {
    final String? title = this.title;
    return SizedBox(
      height: 64,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: title == null
                    ? const CommRideHeaderBrand()
                    : Text(
                        title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
              ),
            ),
            IconButton(
              tooltip: 'Notifikasi',
              onPressed: () => unawaited(onOpenNotifications()),
              icon: const Icon(Icons.notifications_none),
            ),
          ],
        ),
      ),
    );
  }
}
