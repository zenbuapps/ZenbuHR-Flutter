import 'package:hive/hive.dart';

class OfflineClockEntry {
  final String type; // 'clock-in' or 'clock-out'
  final String employeeId;
  final String companyId;
  final String date;
  final String timestamp;
  final double? lat;
  final double? lng;
  final String? address;

  OfflineClockEntry({
    required this.type,
    required this.employeeId,
    required this.companyId,
    required this.date,
    required this.timestamp,
    this.lat,
    this.lng,
    this.address,
  });

  Map<String, dynamic> toJson() => {
        'type': type,
        'employeeId': employeeId,
        'companyId': companyId,
        'date': date,
        'timestamp': timestamp,
        'lat': lat,
        'lng': lng,
        'address': address,
      };

  factory OfflineClockEntry.fromJson(Map<String, dynamic> json) =>
      OfflineClockEntry(
        type: json['type'] as String,
        employeeId: json['employeeId'] as String,
        companyId: json['companyId'] as String,
        date: json['date'] as String,
        timestamp: json['timestamp'] as String,
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
        address: json['address'] as String?,
      );
}

class OfflineClockQueue {
  static const _boxName = 'offline_clocks';

  Future<Box<dynamic>> _openBox() => Hive.openBox(_boxName);

  Future<void> add(OfflineClockEntry entry) async {
    final box = await _openBox();
    await box.add(entry.toJson());
  }

  Future<List<Map<String, dynamic>>> getAll() async {
    final box = await _openBox();
    return box.values
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<int> get pendingCount async {
    final box = await _openBox();
    return box.length;
  }

  Future<void> clear() async {
    final box = await _openBox();
    await box.clear();
  }

  Future<void> removeAt(int index) async {
    final box = await _openBox();
    await box.deleteAt(index);
  }
}
