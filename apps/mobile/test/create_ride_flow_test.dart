import 'package:commride_mobile/src/api/account_api.dart';
import 'package:commride_mobile/src/api/ride_briefing_api.dart';
import 'package:commride_mobile/src/models/club_ride.dart';
import 'package:commride_mobile/src/models/ride_briefing.dart';
import 'package:commride_mobile/src/models/route_planner.dart';
import 'package:commride_mobile/src/screens/ride/create_ride_screen.dart';
import 'package:commride_mobile/src/theme/commride_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_shell_test.dart' as shell;
import 'ride_briefing_screen_test.dart' as briefing;

class _RideApi extends shell.FakeClubRideApi {
  final List<String> calls = <String>[];
  final List<(String, RideRole)> invites = <(String, RideRole)>[];

  Ride _ride(RideStatus status) => Ride(
    id: 'ride-new',
    clubId: 'club-1',
    title: 'Sunmori Kuningan',
    status: status,
    scheduledStartAt: DateTime(2026, 10, 18, 6),
    actualStartAt: null,
    endedAt: null,
    notes: 'Isi bensin penuh.',
  );

  @override
  Future<Ride> createRide(String clubId, RideInput input) async {
    calls.add('create:${input.title}');
    return _ride(RideStatus.draft);
  }

  @override
  Future<void> inviteRideMember({
    required String rideId,
    required String riderId,
    required RideRole role,
  }) async {
    invites.add((riderId, role));
  }

  @override
  Future<Ride> publishRide(String rideId) async {
    calls.add('publish');
    return _ride(RideStatus.published);
  }
}

class _RouteApi extends shell.FakeRoutePlannerApi {
  bool saved = false;

  @override
  Future<SavedRoutePlan?> fetchRoutePlan(String rideId) async =>
      saved ? briefing.routePlan() : null;
}

class _BriefingApi implements RideBriefingApi {
  String? publishedNotes;

  @override
  Future<RideBriefingView> publishBriefing({
    required String rideId,
    required String? notes,
  }) async {
    publishedNotes = notes;
    return briefing.briefingView();
  }

  @override
  Future<RideBriefingView?> fetchBriefing(String rideId) async => null;

  @override
  Future<RideBriefingView> acknowledgeBriefing(String rideId) =>
      throw UnimplementedError();
}

class _MembersApi implements ClubOwnershipApi {
  @override
  Future<List<ClubMember>> listMembers(String clubId) async => <ClubMember>[
    const ClubMember(
      riderId: 'rider-me',
      displayName: 'Saya',
      callsign: null,
      role: ClubRole.owner,
    ),
    const ClubMember(
      riderId: 'rider-budi',
      displayName: 'Budi',
      callsign: 'Kancil',
      role: ClubRole.member,
    ),
    const ClubMember(
      riderId: 'rider-sari',
      displayName: 'Sari',
      callsign: null,
      role: ClubRole.member,
    ),
  ];

  @override
  Future<void> transferOwnership({
    required String clubId,
    required String riderId,
  }) => throw UnimplementedError();
}

void main() {
  late _RideApi rides;
  late _RouteApi routes;
  late _BriefingApi briefings;

  setUp(() {
    rides = _RideApi();
    routes = _RouteApi();
    briefings = _BriefingApi();
  });

  Widget app() => MaterialApp(
    theme: CommRideTheme.light(),
    home: Builder(
      builder: (BuildContext context) => Scaffold(
        body: Center(
          child: FilledButton(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => CreateRideScreen(
                  clubId: 'club-1',
                  clubRideApi: rides,
                  routePlannerApi: routes,
                  rideBriefingApi: briefings,
                  clubOwnershipApi: _MembersApi(),
                  currentRiderId: 'rider-me',
                  onCreated: (_) {},
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(app());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('four steps take a Ride from name to published', (
    WidgetTester tester,
  ) async {
    await open(tester);
    expect(find.text('Langkah 1 dari 4 · Info'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Nama Ride'),
      'Sunmori Kuningan',
    );
    await tester.tap(find.text('Lanjut ke rute'));
    await tester.pumpAndSettle();
    expect(rides.calls, <String>['create:Sunmori Kuningan']);
    expect(find.text('Langkah 2 dari 4 · Rute'), findsOneWidget);

    // Lanjut waits for a saved route.
    final Finder next = find.widgetWithText(FilledButton, 'Lanjut');
    expect(tester.widget<FilledButton>(next).onPressed, isNull);

    await tester.tap(find.text('Atur rute di peta'));
    await tester.pumpAndSettle();
    routes.saved = true;
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Cirebon → Bandung'), findsOneWidget);
    expect(find.text('130 km · sekitar 2 j 30 m'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Langkah 3 dari 4 · Peserta'), findsOneWidget);
    // The creator is already the Leader and is not listed.
    expect(find.text('Saya'), findsNothing);

    await tester.tap(find.text('Budi'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ganti peran'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sweeper').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undang 1 & lanjut'));
    await tester.pumpAndSettle();
    expect(rides.invites, <(String, RideRole)>[
      ('rider-budi', RideRole.sweeper),
    ]);

    expect(find.text('Langkah 4 dari 4 · Terbitkan'), findsOneWidget);
    expect(find.text('1 Rider diundang'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Pesan briefing untuk Rider'),
      'Kumpul 05.45',
    );
    await tester.tap(find.text('Terbitkan Ride'));
    await tester.pumpAndSettle();

    expect(briefings.publishedNotes, 'Kumpul 05.45');
    expect(rides.calls.last, 'publish');
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('skipping the route keeps a draft and cannot publish', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Nama Ride'),
      'Trip Linggarjati',
    );
    await tester.tap(find.text('Lanjut ke rute'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Atur nanti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(find.text('Rute belum diatur'), findsOneWidget);
    final Finder publish = find.widgetWithText(FilledButton, 'Terbitkan Ride');
    expect(tester.widget<FilledButton>(publish).onPressed, isNull);

    await tester.tap(find.text('Simpan draf'));
    await tester.pumpAndSettle();
    expect(rides.calls, <String>['create:Trip Linggarjati']);
    expect(find.text('Ride tersimpan sebagai draf.'), findsOneWidget);
  });

  testWidgets('a name is required before the Draft is created', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Lanjut ke rute'));
    await tester.pumpAndSettle();
    expect(find.text('Nama Ride wajib diisi.'), findsOneWidget);
    expect(rides.calls, isEmpty);
  });
}
