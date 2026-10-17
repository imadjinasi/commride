import 'dart:async';

import 'package:commride_mobile/src/api/ride_join_api.dart';
import 'package:commride_mobile/src/models/club_ride.dart';
import 'package:commride_mobile/src/navigation/app_shell.dart';
import 'package:commride_mobile/src/ride_join/join_links.dart';
import 'package:commride_mobile/src/screens/ride/ride_join_link_sheet.dart';
import 'package:commride_mobile/src/theme/commride_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_shell_test.dart' as shell;

class _JoinApi implements RideJoinApi {
  _JoinApi({this.guestRides = const <ParticipatingRide>[]});

  final List<ParticipatingRide> guestRides;
  final List<String> joined = <String>[];
  final List<bool> codeRequests = <bool>[];
  String code = 'K7P2QX4M';

  @override
  Future<String> joinCode(String rideId, {bool reset = false}) async {
    codeRequests.add(reset);
    if (reset) {
      code = 'ZZ23ABCD';
    }
    return code;
  }

  @override
  Future<RideJoinPreview> preview(String code) async {
    if (code != 'K7P2QX4M') {
      throw const RideJoinApiException(
        statusCode: 404,
        code: 'join_code_not_found',
        message: 'not found',
      );
    }
    return RideJoinPreview(
      rideId: 'ride-x',
      title: 'Sunmori Kuningan',
      status: RideStatus.published,
      scheduledStartAt: DateTime(2026, 10, 18, 6),
      clubName: 'Soloist Riders',
      leaderName: 'Imad',
      participantCount: 3,
      joined: joined.contains(code),
      closed: false,
    );
  }

  @override
  Future<void> join(String code) async => joined.add(code);

  @override
  Future<List<ParticipatingRide>> listMyRides() async => guestRides;
}

ParticipatingRide _guestRide() => ParticipatingRide(
  clubName: 'Soloist Riders',
  item: RideListItem(
    ride: Ride(
      id: 'ride-x',
      clubId: 'club-other',
      title: 'Sunmori Kuningan',
      status: RideStatus.published,
      scheduledStartAt: DateTime(2026, 10, 18, 6),
      actualStartAt: null,
      endedAt: null,
      notes: null,
    ),
    membership: const RideMembership(
      rideId: 'ride-x',
      riderId: 'rider-1',
      role: RideRole.member,
      status: RideMembershipStatus.joined,
    ),
  ),
);

Widget _shell(_JoinApi api, {Stream<Uri>? links}) => MaterialApp(
  theme: CommRideTheme.light(),
  home: AppShell(
    config: shell.testConfig,
    riderProfile: shell.testRider,
    vehicleApi: shell.FakeVehicleApi(),
    clubRideApi: shell.FakeClubRideApi(),
    checkpointApi: shell.FakeCheckpointApi(),
    routePlannerApi: shell.FakeRoutePlannerApi(),
    rideBriefingApi: shell.FakeRideBriefingApi(),
    rideCommsApi: shell.FakeRideCommsApi(),
    rideSosApi: shell.FakeRideSosApi(),
    authGateway: shell.FakeAuthGateway(),
    rideJoinApi: api,
    incomingLinks: links,
  ),
);

void main() {
  group('JoinLinks', () {
    test('reads typed codes, shared links and app links', () {
      expect(JoinLinks.parse('k7p2-qx4m'), 'K7P2QX4M');
      expect(
        JoinLinks.parse(JoinLinks.shareUrl('K7P2QX4M').toString()),
        'K7P2QX4M',
      );
      expect(JoinLinks.parse('commride://gabung/K7P2QX4M'), 'K7P2QX4M');
      expect(JoinLinks.parse('O0I1-L000'), isNull);
      expect(JoinLinks.parse('https://example.com/'), isNull);
      expect(JoinLinks.display('K7P2QX4M'), 'K7P2-QX4M');
    });

    test('share message carries the link and the code', () {
      final String message = JoinLinks.shareMessage(
        rideTitle: 'Sunmori',
        code: 'K7P2QX4M',
      );
      expect(message, contains('gabung/?kode=K7P2QX4M'));
      expect(message, contains('K7P2-QX4M'));
    });
  });

  testWidgets('a code typed in the Ride tab joins as a guest', (
    WidgetTester tester,
  ) async {
    final _JoinApi api = _JoinApi();
    await tester.pumpWidget(_shell(api));
    await tester.tap(find.text('Ride'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Gabung pakai kode'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'k7p2 qx4m');
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(find.text('Sunmori Kuningan'), findsOneWidget);
    expect(find.text('Imad'), findsOneWidget);
    expect(find.text('3 Rider sudah ikut'), findsOneWidget);

    await tester.tap(find.text('Ikut Ride ini'));
    await tester.pumpAndSettle();
    expect(api.joined, <String>['K7P2QX4M']);
    expect(find.text('Gabung pakai kode'), findsOneWidget);
  });

  testWidgets('a wrong code is rejected before calling the server', (
    WidgetTester tester,
  ) async {
    final _JoinApi api = _JoinApi();
    await tester.pumpWidget(_shell(api));
    await tester.tap(find.text('Ride'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gabung pakai kode'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.textContaining('8 huruf/angka'), findsOneWidget);
  });

  testWidgets('guest Rides from other Clubs are listed and marked Tamu', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _shell(_JoinApi(guestRides: <ParticipatingRide>[_guestRide()])),
    );
    await tester.tap(find.text('Ride'));
    await tester.pumpAndSettle();

    expect(find.text('Sunmori Kuningan'), findsOneWidget);
    expect(find.textContaining('Tamu'), findsOneWidget);
  });

  testWidgets('an opened link shows the join preview', (
    WidgetTester tester,
  ) async {
    final StreamController<Uri> links = StreamController<Uri>();
    addTearDown(links.close);
    await tester.pumpWidget(_shell(_JoinApi(), links: links.stream));
    await tester.pumpAndSettle();

    links.add(Uri.parse('commride://gabung/K7P2QX4M'));
    await tester.pumpAndSettle();
    expect(find.text('Gabung Ride'), findsOneWidget);
    expect(find.text('Ikut Ride ini'), findsOneWidget);
  });

  testWidgets('an expired code explains what to do', (
    WidgetTester tester,
  ) async {
    final StreamController<Uri> links = StreamController<Uri>();
    addTearDown(links.close);
    await tester.pumpWidget(_shell(_JoinApi(), links: links.stream));
    await tester.pumpAndSettle();

    links.add(Uri.parse('commride://gabung/ZZ23ABCD'));
    await tester.pumpAndSettle();
    expect(find.text('Kode ZZ23-ABCD tidak berlaku'), findsOneWidget);
  });

  testWidgets('Leader shares to WhatsApp and can reset the link', (
    WidgetTester tester,
  ) async {
    final _JoinApi api = _JoinApi();
    final List<Uri> opened = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: CommRideTheme.light(),
        home: Scaffold(
          body: RideJoinLinkSheet(
            rideId: 'ride-x',
            rideTitle: 'Sunmori Kuningan',
            api: api,
            openUrl: (Uri uri) async {
              opened.add(uri);
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('K7P2-QX4M'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('ride-join-qr')), findsOneWidget);

    await tester.tap(find.text('Kirim ke WhatsApp'));
    await tester.pumpAndSettle();
    expect(opened.single.host, 'wa.me');
    expect(opened.single.queryParameters['text'], contains('K7P2QX4M'));

    await tester.ensureVisible(find.textContaining('Ganti link'));
    await tester.tap(find.textContaining('Ganti link'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Ganti link'));
    await tester.pumpAndSettle();
    expect(api.codeRequests, <bool>[false, true]);
    expect(find.text('ZZ23-ABCD'), findsOneWidget);
  });
}
