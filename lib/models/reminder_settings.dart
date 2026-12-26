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

/// Sounds a reminder can play. [id] is what gets saved in
/// [ReminderSettings.soundName].
enum ReminderSound {
  system('default', 'Default System Sound', null),
  chime('chime', 'Chime', 'reminder_chime'),
  bell('bell', 'Bell', 'reminder_bell'),
  ding('ding', 'Ding', 'reminder_ding'),
  tone('tone', 'Notification Tone', 'reminder_tone'),
  silent('silent', 'Silent (Vibrate Only)', null);

  final String id;
  final String label;

  /// Name of the file in android/app/src/main/res/raw, without extension.
  final String? androidResource;

  const ReminderSound(this.id, this.label, this.androidResource);

  static ReminderSound fromId(String id) =>
      values.firstWhere((s) => s.id == id, orElse: () => system);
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

  // Legacy offset field
  @HiveField(4)
  final ReminderOffset offset;

  @HiveField(5)
  final String soundName;

  @HiveField(6)
  final bool vibrationEnabled;

  // New independent fields (fallback to defaults if missing)
  @HiveField(7, defaultValue: 15)
  final int breakfastStartOffset;

  @HiveField(8, defaultValue: -1)
  final int breakfastEndOffset;

  @HiveField(9, defaultValue: 15)
  final int lunchStartOffset;

  @HiveField(10, defaultValue: -1)
  final int lunchEndOffset;

  @HiveField(11, defaultValue: 15)
  final int snacksStartOffset;

  @HiveField(12, defaultValue: -1)
  final int snacksEndOffset;

  @HiveField(13, defaultValue: 15)
  final int dinnerStartOffset;

  @HiveField(14, defaultValue: -1)
  final int dinnerEndOffset;

  const ReminderSettings({
    this.breakfastEnabled = true,
    this.lunchEnabled = true,
    this.snacksEnabled = true,
    this.dinnerEnabled = true,
    this.offset = ReminderOffset.fifteenMinutes,
    this.soundName = 'default',
    this.vibrationEnabled = true,
    this.breakfastStartOffset = 15,
    this.breakfastEndOffset = -1,
    this.lunchStartOffset = 15,
    this.lunchEndOffset = -1,
    this.snacksStartOffset = 15,
    this.snacksEndOffset = -1,
    this.dinnerStartOffset = 15,
    this.dinnerEndOffset = -1,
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
    int? breakfastStartOffset,
    int? breakfastEndOffset,
    int? lunchStartOffset,
    int? lunchEndOffset,
    int? snacksStartOffset,
    int? snacksEndOffset,
    int? dinnerStartOffset,
    int? dinnerEndOffset,
  }) =>
      ReminderSettings(
        breakfastEnabled: breakfastEnabled ?? this.breakfastEnabled,
        lunchEnabled: lunchEnabled ?? this.lunchEnabled,
        snacksEnabled: snacksEnabled ?? this.snacksEnabled,
        dinnerEnabled: dinnerEnabled ?? this.dinnerEnabled,
        offset: offset ?? this.offset,
        soundName: soundName ?? this.soundName,
        vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
        breakfastStartOffset: breakfastStartOffset ?? this.breakfastStartOffset,
        breakfastEndOffset: breakfastEndOffset ?? this.breakfastEndOffset,
        lunchStartOffset: lunchStartOffset ?? this.lunchStartOffset,
        lunchEndOffset: lunchEndOffset ?? this.lunchEndOffset,
        snacksStartOffset: snacksStartOffset ?? this.snacksStartOffset,
        snacksEndOffset: snacksEndOffset ?? this.snacksEndOffset,
        dinnerStartOffset: dinnerStartOffset ?? this.dinnerStartOffset,
        dinnerEndOffset: dinnerEndOffset ?? this.dinnerEndOffset,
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
        breakfastStartOffset,
        breakfastEndOffset,
        lunchStartOffset,
        lunchEndOffset,
        snacksStartOffset,
        snacksEndOffset,
        dinnerStartOffset,
        dinnerEndOffset,
      ];
}
