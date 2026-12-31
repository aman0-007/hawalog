/// CPCB's six AQI levels, and time helpers. Times in the data are UTC; people in
/// India read them in IST.
library;

class Level {
  const Level(this.name, this.from, this.to);
  final String name;
  final int from, to;
}

const levels = [
  Level('Good', 0, 50),
  Level('Satisfactory', 51, 100),
  Level('Moderate', 101, 200),
  Level('Poor', 201, 300),
  Level('Very poor', 301, 400),
  Level('Severe', 401, 500),
];

/// 0 for Good up to 5 for Severe, or null when there is no AQI.
int? levelOf(num? aqi) {
  if (aqi == null) return null;
  final index = levels.indexWhere((level) => aqi <= level.to);
  return index < 0 ? levels.length - 1 : index;
}

String levelName(num? aqi) => aqi == null ? 'No data' : levels[levelOf(aqi)!].name;

int? average(Iterable<num?> values) {
  final known = values.whereType<num>().toList();
  if (known.isEmpty) return null;
  return (known.reduce((a, b) => a + b) / known.length).round();
}

/// The feed is read every 3 hours, so 9 hours means that about two runs were missed.
const staleAfterHours = 9;

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sept', 'Oct', 'Nov', 'Dec'];

DateTime toIst(String utc) => DateTime.parse(utc).toUtc().add(const Duration(hours: 5, minutes: 30));

String dayText(DateTime time) => '${time.day} ${_months[time.month - 1]}';
String fullDay(DateTime time) => '${dayText(time)} ${time.year}';
String clock(DateTime time) => '${(time.hour + 11) % 12 + 1} ${time.hour < 12 ? 'am' : 'pm'}';
String moment(DateTime time) =>
    '${fullDay(time)}, ${(time.hour + 11) % 12 + 1}:${time.minute.toString().padLeft(2, '0')} '
    '${time.hour < 12 ? 'am' : 'pm'} IST';
