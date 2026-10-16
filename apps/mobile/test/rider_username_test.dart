import 'package:commride_mobile/src/api/rider_profile_api.dart';
import 'package:commride_mobile/src/api/vehicle_api.dart';
import 'package:commride_mobile/src/auth/auth_gateway.dart';
import 'package:commride_mobile/src/models/rider_profile.dart';
import 'package:commride_mobile/src/models/username.dart';
import 'package:commride_mobile/src/models/vehicle_profile.dart';
import 'package:commride_mobile/src/screens/profile/profile_screen.dart';
import 'package:commride_mobile/src/screens/profile/rider_profile_onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _ProfileApi implements RiderProfileApi {
  final List<RiderProfileInput> saved = <RiderProfileInput>[];
  Set<String> taken = <String>{};

  @override
  Future<RiderProfile?> fetchProfile() async => null;

  @override
  Future<RiderProfile> saveProfile(RiderProfileInput input) async {
    saved.add(input);
    if (taken.contains(input.username)) {
      throw const RiderProfileApiException(
        statusCode: 409,
        message: 'taken',
        code: 'username_taken',
      );
    }
    return RiderProfile(
      id: 'rider-1',
      displayName: input.displayName,
      callsign: input.callsign,
      homeArea: input.homeArea,
      username: input.username,
    );
  }
}

class _NoVehicles implements VehicleApi {
  @override
  Future<List<VehicleProfile>> listVehicles() async => <VehicleProfile>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth implements AuthGateway {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('usernames are normalized and validated', () {
    expect(normalizeUsername(' @Imad_Rider '), 'imad_rider');
    expect(normalizeUsername('ab'), isNull);
    expect(normalizeUsername('1imad'), isNull);
    expect(normalizeUsername('imad rider'), isNull);
  });

  testWidgets('onboarding asks for a username and reports a taken one', (
    WidgetTester tester,
  ) async {
    final _ProfileApi api = _ProfileApi()..taken = <String>{'imad'};
    RiderProfile? done;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderProfileOnboardingScreen(
          riderProfileApi: api,
          onSaved: (RiderProfile profile) => done = profile,
        ),
      ),
    );

    await tester.enterText(find.byType(TextField).at(0), 'Imad');
    await tester.enterText(find.byType(TextField).at(1), 'x');
    await tester.ensureVisible(find.text('Simpan profil'));
    await tester.tap(find.text('Simpan profil'));
    await tester.pump();
    expect(find.textContaining('Username belum valid'), findsOneWidget);
    expect(api.saved, isEmpty);

    await tester.enterText(find.byType(TextField).at(1), '@Imad');
    await tester.tap(find.text('Simpan profil'));
    await tester.pumpAndSettle();
    expect(find.textContaining('@imad sudah dipakai'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(1), 'imad2');
    await tester.tap(find.text('Simpan profil'));
    await tester.pumpAndSettle();
    expect(done?.username, 'imad2');
  });

  testWidgets('Profile lets an existing Rider create a username', (
    WidgetTester tester,
  ) async {
    final _ProfileApi api = _ProfileApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileScreen(
            riderProfile: const RiderProfile(
              id: 'rider-1',
              displayName: 'Imad',
              callsign: null,
              homeArea: null,
            ),
            riderProfileApi: api,
            vehicleApi: _NoVehicles(),
            authGateway: _Auth(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Belum punya username'), findsOneWidget);
    await tester.tap(find.text('Buat username'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Imad');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(api.saved.single.username, 'imad');
    expect(api.saved.single.displayName, 'Imad');
    expect(find.text('@imad'), findsOneWidget);
  });
}
