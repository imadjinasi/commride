/// Join codes and links for sharing a Ride (e.g. in a WhatsApp group).
///
/// The shared link points at the public CommRide site, which opens the app
/// through `commride://gabung/CODE` and also shows the code for typing.
abstract final class JoinLinks {
  static const String alphabet = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
  static const int length = 8;

  static final Uri _site = Uri.parse(
    'https://imadjinasi.github.io/commride/gabung/',
  );

  /// "K7P2QX4M" → "K7P2-QX4M".
  static String display(String code) => code.length == length
      ? '${code.substring(0, 4)}-${code.substring(4)}'
      : code;

  static Uri shareUrl(String code) =>
      _site.replace(queryParameters: <String, String>{'kode': code});

  /// Message for WhatsApp: the link plus the code for manual entry.
  static String shareMessage({
    required String rideTitle,
    required String code,
  }) =>
      'Ayo ikut Ride "$rideTitle" di CommRide.\n'
      'Buka: ${shareUrl(code)}\n'
      'Atau masukkan kode ${display(code)} di menu Ride → Gabung pakai kode.';

  /// Accepts a typed code ("k7p2 qx4m"), the shared https link, or the app
  /// link `commride://gabung/CODE`. Returns null when nothing valid is found.
  static String? parse(String input) {
    final String trimmed = input.trim();
    final Uri? uri = Uri.tryParse(trimmed);
    if (uri != null && uri.hasScheme) {
      return fromUri(uri);
    }
    return normalize(trimmed);
  }

  static String? fromUri(Uri uri) {
    if (uri.scheme == 'commride' && uri.host == 'gabung') {
      return uri.pathSegments.isEmpty
          ? null
          : normalize(uri.pathSegments.first);
    }
    final String? kode = uri.queryParameters['kode'];
    if ((uri.scheme == 'https' || uri.scheme == 'http') && kode != null) {
      return normalize(kode);
    }
    return null;
  }

  static String? normalize(String raw) {
    final String code = raw.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    if (code.length != length) {
      return null;
    }
    for (final int unit in code.codeUnits) {
      if (!alphabet.contains(String.fromCharCode(unit))) {
        return null;
      }
    }
    return code;
  }
}
