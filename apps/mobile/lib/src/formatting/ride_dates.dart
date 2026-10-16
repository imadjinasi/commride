/// Short Indonesian date for Ride schedules, e.g. "Sab, 18 Okt · 23.10".
/// The year only appears when it is not the current one.
String formatRideDateTime(DateTime value, {DateTime? now}) {
  const List<String> days = <String>[
    'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min', //
  ];
  const List<String> months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', //
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  String two(int number) => number.toString().padLeft(2, '0');
  final int currentYear = (now ?? DateTime.now()).year;
  final String year = value.year == currentYear ? '' : ' ${value.year}';
  return '${days[value.weekday - 1]}, ${value.day} ${months[value.month - 1]}'
      '$year · ${two(value.hour)}.${two(value.minute)}';
}
