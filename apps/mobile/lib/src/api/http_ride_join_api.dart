import 'dart:convert';

import 'package:http/http.dart' as http;

import '../auth/auth_gateway.dart';
import '../models/club_ride.dart';
import 'ride_join_api.dart';

class HttpRideJoinApi implements RideJoinApi {
  HttpRideJoinApi({
    required Uri apiBaseUrl,
    required AuthGateway authGateway,
    http.Client? client,
  }) : _apiBaseUrl = apiBaseUrl,
       _authGateway = authGateway,
       _client = client ?? http.Client();

  final Uri _apiBaseUrl;
  final AuthGateway _authGateway;
  final http.Client _client;

  @override
  Future<String> joinCode(String rideId, {bool reset = false}) async {
    final http.Response response = await _client.post(
      _apiBaseUrl.resolve('/v1/rides/${Uri.encodeComponent(rideId)}/join-link'),
      headers: await _headers(json: true),
      body: jsonEncode(<String, Object?>{'reset': reset}),
    );
    final Object? code = _read(response)['code'];
    if (code is! String) {
      throw const RideJoinApiException(
        statusCode: 500,
        code: null,
        message: 'CommRide API response does not contain a join code.',
      );
    }
    return code;
  }

  @override
  Future<RideJoinPreview> preview(String code) async {
    final http.Response response = await _client.get(
      _apiBaseUrl.resolve('/v1/join/${Uri.encodeComponent(code)}'),
      headers: await _headers(),
    );
    return RideJoinPreview.fromJson(_read(response));
  }

  @override
  Future<void> join(String code) async {
    final http.Response response = await _client.post(
      _apiBaseUrl.resolve('/v1/join/${Uri.encodeComponent(code)}'),
      headers: await _headers(),
    );
    _read(response);
  }

  @override
  Future<List<ParticipatingRide>> listMyRides() async {
    final http.Response response = await _client.get(
      _apiBaseUrl.resolve('/v1/me/rides'),
      headers: await _headers(),
    );
    final Object? rides = _read(response)['rides'];
    if (rides is! List<Object?>) {
      throw const RideJoinApiException(
        statusCode: 500,
        code: null,
        message: 'CommRide API response does not contain a Ride list.',
      );
    }
    return rides
        .whereType<Map<String, Object?>>()
        .map(
          (Map<String, Object?> json) => ParticipatingRide(
            item: RideListItem.fromJson(json),
            clubName: json['clubName']! as String,
          ),
        )
        .toList(growable: false);
  }

  Future<Map<String, String>> _headers({bool json = false}) async {
    final String token = await _authGateway.idToken();
    return <String, String>{
      'authorization': 'Bearer $token',
      if (json) 'content-type': 'application/json',
    };
  }

  Map<String, Object?> _read(http.Response response) {
    final Object? decoded = response.body.isEmpty
        ? <String, Object?>{}
        : jsonDecode(response.body);
    final Map<String, Object?> body = decoded is Map<String, Object?>
        ? decoded
        : <String, Object?>{};
    if (response.statusCode == 200) {
      return body;
    }
    final Object? error = body['error'];
    String? code;
    String message = 'CommRide API request failed.';
    if (error is Map<String, Object?>) {
      code = error['code'] as String?;
      message = (error['message'] as String?) ?? message;
    }
    throw RideJoinApiException(
      statusCode: response.statusCode,
      code: code,
      message: message,
    );
  }
}
