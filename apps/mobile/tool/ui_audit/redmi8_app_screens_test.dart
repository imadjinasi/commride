// Renders the main CommRide screens at Redmi 8 size for a whole-app UI audit.
//
//   flutter test tool/ui_audit/redmi8_app_screens_test.dart
//
// PNGs are written to build/ui_audit/app_*.png.

import 'package:commride_mobile/src/api/rider_profile_api.dart';
import 'package:commride_mobile/src/auth/auth_gateway.dart';
import 'package:commride_mobile/src/models/rider_profile.dart';
import 'package:commride_mobile/src/models/club_ride.dart';
import 'package:commride_mobile/src/navigation/app_shell.dart';
import 'package:commride_mobile/src/screens/auth/sign_in_screen.dart';
import 'package:commride_mobile/src/screens/profile/rider_profile_onboarding_screen.dart';
import 'package:commride_mobile/src/screens/ride/create_ride_screen.dart';
import 'package:commride_mobile/src/screens/ride/ride_detail_screen.dart';
import 'package:commride_mobile/src/screens/ride/route_planner_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../test/app_shell_test.dart' as shell;
import 'redmi8_ride_screens_test.dart' as rh;

const Club _club = Club(
  id: 'club-1',
  name: 'Soloist Riders Cirebon',
  slug: 'soloist',
  homeArea: 'Cirebon',
  description: 'Touring santai akhir pekan.',
  visibility: ClubVisibility.private,
);

ClubListItem _clubItem() => const ClubListItem(
  club: _club,
  membership: ClubMembership(
    clubId: 'club-1',
    riderId: 'rider-1',
    role: ClubRole.owner,
    status: ClubMembershipStatus.active,
  ),
);

RideListItem _ride(
  String id,
  String title,
  RideStatus status, {
  RideRole role = RideRole.leader,
}) {
  final DateTime now = DateTime.now();
  return RideListItem(
    ride: Ride(
      id: id,
      clubId: 'club-1',
      title: title,
      status: status,
      scheduledStartAt: now.add(const Duration(days: 2)),
      actualStartAt:
          status == RideStatus.active || status == RideStatus.completed
          ? now.subtract(const Duration(hours: 1))
          : null,
      endedAt: status == RideStatus.completed ? now : null,
      notes: 'Kumpul di SPBU Kalitanjung, isi bensin penuh.',
    ),
    membership: RideMembership(
      rideId: id,
      riderId: 'rider-1',
      role: role,
      status: RideMembershipStatus.active,
    ),
  );
}

final List<RideListItem> _rides = <RideListItem>[
  _ride('ride-a', 'Pangandaran Weekend', RideStatus.active),
  _ride('ride-b', 'Sunmori Kuningan', RideStatus.published),
  _ride('ride-c', 'Trip Linggarjati', RideStatus.draft),
  _ride('ride-d', 'Touring Garut', RideStatus.completed),
];

shell.FakeClubRideApi _api() => shell.FakeClubRideApi(
  clubs: <ClubListItem>[_clubItem()],
  rides: <String, List<RideListItem>>{'club-1': _rides},
);

class _AuthGateway extends shell.FakeAuthGateway implements GoogleAuthGateway {
  @override
  Future<void> signInWithGoogle() async {}
}

class _ProfileApi implements RiderProfileApi {
  @override
  Future<RiderProfile?> fetchProfile() async => null;

  @override
  Future<RiderProfile> saveProfile(RiderProfileInput input) async =>
      throw UnimplementedError();
}

Future<void> _settle(WidgetTester tester) async {
  // Let asset images (brand icon) finish decoding before the capture.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  for (int i = 0; i < 10; i += 1) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(rh.loadRealFonts);

  Future<void> shot(
    WidgetTester tester,
    String name,
    Widget screen, {
    Future<void> Function()? then,
    bool dark = false,
  }) async {
    rh.useRedmi8(tester);
    await tester.pumpWidget(rh.frame(screen, dark: dark));
    await _settle(tester);
    if (then != null) {
      await then();
      await _settle(tester);
    }
    await rh.capture(tester, 'app_$name');
    await tester.pumpWidget(const SizedBox.shrink());
    debugDisableShadows = true;
  }

  AppShell appShell() => AppShell(
    config: shell.testConfig,
    riderProfile: shell.testRider,
    vehicleApi: shell.FakeVehicleApi(),
    clubRideApi: _api(),
    checkpointApi: shell.FakeCheckpointApi(),
    routePlannerApi: shell.FakeRoutePlannerApi(),
    rideBriefingApi: shell.FakeRideBriefingApi(),
    rideCommsApi: shell.FakeRideCommsApi(),
    rideSosApi: shell.FakeRideSosApi(),
    authGateway: shell.FakeAuthGateway(),
  );

  testWidgets('sign in', (WidgetTester tester) async {
    await shot(tester, '01_sign_in', SignInScreen(authGateway: _AuthGateway()));
  });

  testWidgets('onboarding', (WidgetTester tester) async {
    await shot(
      tester,
      '02_onboarding',
      RiderProfileOnboardingScreen(
        riderProfileApi: _ProfileApi(),
        onSaved: (_) {},
      ),
    );
  });

  for (final (String name, IconData icon, bool dark) tab
      in <(String, IconData, bool)>[
        ('03_home', Icons.home_outlined, false),
        ('03_home_dark', Icons.home_outlined, true),
        ('04_ride_tab', Icons.route_outlined, false),
        ('04_ride_tab_dark', Icons.route_outlined, true),
        ('06_clubs', Icons.groups_outlined, false),
        ('07_profile', Icons.person_outline, false),
        ('07_profile_dark', Icons.person_outline, true),
      ]) {
    testWidgets(tab.$1, (WidgetTester tester) async {
      await shot(
        tester,
        tab.$1,
        appShell(),
        dark: tab.$3,
        then: () async {
          final Finder target = find.byIcon(tab.$2);
          if (target.evaluate().isNotEmpty) {
            await tester.tap(target.last);
          }
        },
      );
    });
  }

  for (final RideListItem item in _rides) {
    testWidgets('ride detail ${item.ride.status.name}', (
      WidgetTester tester,
    ) async {
      await shot(
        tester,
        '08_ride_detail_${item.ride.status.name}',
        RideDetailScreen(
          item: item,
          clubRideApi: _api(),
          checkpointApi: shell.FakeCheckpointApi(),
          routePlannerApi: shell.FakeRoutePlannerApi(),
          rideBriefingApi: shell.FakeRideBriefingApi(),
          rideCommsApi: shell.FakeRideCommsApi(),
          rideSosApi: shell.FakeRideSosApi(),
          onChanged: () {},
        ),
      );
    });
  }

  testWidgets('create ride', (WidgetTester tester) async {
    await shot(
      tester,
      '09_create_ride',
      CreateRideScreen(
        clubId: 'club-1',
        clubRideApi: _api(),
        routePlannerApi: shell.FakeRoutePlannerApi(),
        rideBriefingApi: shell.FakeRideBriefingApi(),
        onCreated: (_) {},
      ),
    );
  });

  testWidgets('route planner', (WidgetTester tester) async {
    await shot(
      tester,
      '10_route_planner',
      RoutePlannerScreen(
        rideId: 'ride-c',
        routePlannerApi: shell.FakeRoutePlannerApi(),
        canEdit: true,
      ),
    );
  });
}
