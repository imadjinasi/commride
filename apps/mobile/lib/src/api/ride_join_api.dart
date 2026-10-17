import '../models/club_ride.dart';

/// What a Rider sees before joining a Ride through its join code.
class RideJoinPreview {
  const RideJoinPreview({
    required this.rideId,
    required this.title,
    required this.status,
    required this.scheduledStartAt,
    required this.clubName,
    required this.leaderName,
    required this.participantCount,
    required this.joined,
    required this.closed,
  });

  final String rideId;
  final String title;
  final RideStatus status;
  final DateTime? scheduledStartAt;
  final String clubName;
  final String? leaderName;
  final int participantCount;

  /// The Rider already takes part in this Ride.
  final bool joined;

  /// Completed or cancelled: joining is no longer possible.
  final bool closed;

  factory RideJoinPreview.fromJson(Map<String, Object?> json) {
    final Map<String, Object?> ride = json['ride']! as Map<String, Object?>;
    final String? start = ride['scheduledStartAt'] as String?;
    return RideJoinPreview(
      rideId: ride['rideId']! as String,
      title: ride['title']! as String,
      status: RideStatus.fromWireValue(ride['status']! as String),
      scheduledStartAt: start == null ? null : DateTime.parse(start),
      clubName: ride['clubName']! as String,
      leaderName: ride['leaderName'] as String?,
      participantCount: (ride['participantCount']! as num).toInt(),
      joined: json['joined'] == true,
      closed: json['closed'] == true,
    );
  }
}

/// A Ride the Rider takes part in, possibly from a Club they are not in.
class ParticipatingRide {
  const ParticipatingRide({required this.item, required this.clubName});

  final RideListItem item;
  final String clubName;
}

abstract interface class RideJoinApi {
  /// Leader only. Returns the Ride's code; `reset` replaces it.
  Future<String> joinCode(String rideId, {bool reset = false});

  Future<RideJoinPreview> preview(String code);

  Future<void> join(String code);

  Future<List<ParticipatingRide>> listMyRides();
}

class RideJoinApiException implements Exception {
  const RideJoinApiException({
    required this.statusCode,
    required this.code,
    required this.message,
  });

  final int statusCode;
  final String? code;
  final String message;

  @override
  String toString() => 'RideJoinApiException($statusCode, $code, $message)';
}
