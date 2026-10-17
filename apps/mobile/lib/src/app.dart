import 'package:flutter/material.dart';

import 'api/checkpoint_api.dart';
import 'api/club_ride_api.dart';
import 'api/account_api.dart';
import 'api/ride_join_api.dart';
import 'api/notification_api.dart';
import 'api/push_token_api.dart';
import 'api/rider_profile_api.dart';
import 'api/ride_briefing_api.dart';
import 'api/ride_comms_api.dart';
import 'api/ride_recap_api.dart';
import 'api/ride_sos_api.dart';
import 'api/route_planner_api.dart';
import 'api/vehicle_api.dart';
import 'auth/auth_gateway.dart';
import 'auth/auth_gate.dart';
import 'config/app_config.dart';
import 'maps/map_style_scope.dart';
import 'push/ride_push_messaging.dart';
import 'screens/setup/setup_required_screen.dart';
import 'theme/appearance.dart';
import 'theme/commride_theme.dart';

class CommRideApp extends StatelessWidget {
  const CommRideApp({
    required this.config,
    required this.authGateway,
    required this.riderProfileApi,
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
    this.pushTokenApi,
    this.pushMessaging,
    this.pushPlatform,
    this.appearance,
    super.key,
  });

  final AppConfig config;
  final AuthGateway authGateway;
  final RiderProfileApi riderProfileApi;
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
  final PushTokenApi? pushTokenApi;
  final RidePushMessaging? pushMessaging;
  final RidePushPlatform? pushPlatform;

  /// Light/dark choice; follows the phone when not provided.
  final AppearanceController? appearance;

  static final AppearanceController _systemAppearance = AppearanceController();

  @override
  Widget build(BuildContext context) {
    final AppearanceController appearance =
        this.appearance ?? _systemAppearance;
    return ListenableBuilder(
      listenable: appearance,
      builder: (BuildContext context, Widget? _) => MaterialApp(
        title: 'CommRide',
        debugShowCheckedModeBanner:
            config.environment != AppEnvironment.production,
        theme: CommRideTheme.light(),
        darkTheme: CommRideTheme.dark(),
        themeMode: appearance.mode,
        builder: (BuildContext context, Widget? child) => AppearanceScope(
          controller: appearance,
          child: MapStyleScope(
            styleUrl: config.mapStyleUrl,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
        home: AuthGate(
          config: config,
          authGateway: authGateway,
          riderProfileApi: riderProfileApi,
          vehicleApi: vehicleApi,
          clubRideApi: clubRideApi,
          checkpointApi: checkpointApi,
          routePlannerApi: routePlannerApi,
          rideBriefingApi: rideBriefingApi,
          rideCommsApi: rideCommsApi,
          rideSosApi: rideSosApi,
          rideRecapApi: rideRecapApi,
          notificationApi: notificationApi,
          accountDeletionApi: accountDeletionApi,
          clubOwnershipApi: clubOwnershipApi,
          rideJoinApi: rideJoinApi,
          incomingLinks: incomingLinks,
          pushTokenApi: pushTokenApi,
          pushMessaging: pushMessaging,
          pushPlatform: pushPlatform,
        ),
      ),
    );
  }
}

class CommRideSetupApp extends StatelessWidget {
  const CommRideSetupApp({
    required this.config,
    required this.message,
    super.key,
  });

  final AppConfig config;
  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CommRide',
      debugShowCheckedModeBanner:
          config.environment != AppEnvironment.production,
      theme: CommRideTheme.light(),
      darkTheme: CommRideTheme.dark(),
      home: SetupRequiredScreen(message: message),
    );
  }
}
