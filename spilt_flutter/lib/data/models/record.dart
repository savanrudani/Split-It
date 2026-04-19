import 'package:hive/hive.dart';

part 'record.g.dart';

/// A generic local record stored in Hive.
/// [synced] = false means it hasn't been pushed to the server yet.
@HiveType(typeId: 0)
class Record extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String type; // e.g. 'transaction', 'split'

  @HiveField(2)
  Map<String, dynamic> data;

  @HiveField(3)
  bool synced;

  @HiveField(4)
  DateTime createdAt;

  @HiveField(5)
  DateTime updatedAt;

  Record({
    required this.id,
    required this.type,
    required this.data,
    this.synced = false,
    required this.createdAt,
    required this.updatedAt,
  });

  Record copyWith({
    String? id,
    String? type,
    Map<String, dynamic>? data,
    bool? synced,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Record(
      id: id ?? this.id,
      type: type ?? this.type,
      data: data ?? this.data,
      synced: synced ?? this.synced,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'data': data,
        'synced': synced,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Record.fromJson(Map<String, dynamic> json) => Record(
        id: json['id'] as String,
        type: json['type'] as String,
        data: Map<String, dynamic>.from(json['data'] as Map),
        synced: json['synced'] as bool? ?? true,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
}
