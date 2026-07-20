import 'package:hive/hive.dart';
import 'package:equatable/equatable.dart';

part 'reminder_settings.g.dart';

/// How many minutes before a meal should the reminder fire.
@HiveType(typeId: 4)
enum ReminderOffset {
  @HiveField(0)
  fiveMinutes,

  @HiveField(1)
  tenMinutes,

  @HiveField(2)
  fifteenMinutes,

  @HiveField(3)
  thirtyMinutes,

  @HiveField(4)
  oneHour;

  int get minutes => switch (this) {
        ReminderOffset.fiveMinutes => 5,
        ReminderOffset.tenMinutes => 10,
        ReminderOffset.fifteenMinutes => 15,
        ReminderOffset.thirtyMinutes => 30,
        ReminderOffset.oneHour => 60,
      };

  String get displayLabel => switch (this) {
        ReminderOffset.fiveMinutes => '5 min before',
        ReminderOffset.tenMinutes => '10 min before',
        ReminderOffset.fifteenMinutes => '15 min before',
        ReminderOffset.thirtyMinutes => '30 min before',
        ReminderOffset.oneHour => '1 hour before',
      };
}

/// Reminder settings for all meal types.
@HiveType(typeId: 5)
class ReminderSettings extends Equatable {
  @HiveField(0)
  final bool breakfastEnabled;

  @HiveField(1)
  final bool lunchEnabled;

  @HiveField(2)
  final bool snacksEnabled;

  @HiveField(3)
  final bool dinnerEnabled;

  @HiveField(4)
  final ReminderOffset offset;

  @HiveField(5)
  final String soundName;

  @HiveField(6)
  final bool vibrationEnabled;

  const ReminderSettings({
    this.breakfastEnabled = true,
    this.lunchEnabled = true,
    this.snacksEnabled = true,
    this.dinnerEnabled = true,
    this.offset = ReminderOffset.fifteenMinutes,
    this.soundName = 'default',
    this.vibrationEnabled = true,
  });

  /// Default reminder settings.
  factory ReminderSettings.defaults() => const ReminderSettings();

  ReminderSettings copyWith({
    bool? breakfastEnabled,
    bool? lunchEnabled,
    bool? snacksEnabled,
    bool? dinnerEnabled,
    ReminderOffset? offset,
    String? soundName,
    bool? vibrationEnabled,
  }) =>
      ReminderSettings(
        breakfastEnabled: breakfastEnabled ?? this.breakfastEnabled,
        lunchEnabled: lunchEnabled ?? this.lunchEnabled,
        snacksEnabled: snacksEnabled ?? this.snacksEnabled,
        dinnerEnabled: dinnerEnabled ?? this.dinnerEnabled,
        offset: offset ?? this.offset,
        soundName: soundName ?? this.soundName,
        vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      );

  @override
  List<Object?> get props => [
        breakfastEnabled,
        lunchEnabled,
        snacksEnabled,
        dinnerEnabled,
        offset,
        soundName,
        vibrationEnabled,
      ];
}
