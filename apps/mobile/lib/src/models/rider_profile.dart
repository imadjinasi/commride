class RiderProfile {
  const RiderProfile({
    required this.id,
    required this.displayName,
    required this.callsign,
    required this.homeArea,
    this.username,
  });

  final String id;
  final String displayName;
  final String? username;
  final String? callsign;
  final String? homeArea;

  factory RiderProfile.fromJson(Map<String, Object?> json) {
    return RiderProfile(
      id: json['id'] as String,
      displayName: json['displayName'] as String,
      username: json['username'] as String?,
      callsign: json['callsign'] as String?,
      homeArea: json['homeArea'] as String?,
    );
  }
}

class RiderProfileInput {
  const RiderProfileInput({
    required this.displayName,
    this.callsign,
    this.homeArea,
    this.username,
  });

  final String displayName;
  final String? callsign;
  final String? homeArea;

  /// Left out of the request when null, so the server keeps the current one.
  final String? username;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'displayName': displayName,
      'callsign': callsign,
      'homeArea': homeArea,
      if (username != null) 'username': username,
    };
  }
}
