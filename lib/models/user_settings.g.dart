// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_settings.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UserSettingsAdapter extends TypeAdapter<UserSettings> {
  @override
  final int typeId = 7;

  @override
  UserSettings read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return UserSettings(
      themeMode: fields[0] as String,
      notificationsEnabled: fields[1] as bool,
      reminderSettings: fields[2] as ReminderSettings,
      mealTimes: (fields[3] as Map).cast<String, String>(),
      is24HourFormat: fields[4] as bool,
      showNutritionInfo: fields[5] as bool,
      languageCode: fields[6] as String,
      mealPreference: fields[7] as String? ?? 'Veg',
      hasSelectedPreference: fields[8] as bool? ?? false,
    );
  }

  @override
  void write(BinaryWriter writer, UserSettings obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)
      ..write(obj.themeMode)
      ..writeByte(1)
      ..write(obj.notificationsEnabled)
      ..writeByte(2)
      ..write(obj.reminderSettings)
      ..writeByte(3)
      ..write(obj.mealTimes)
      ..writeByte(4)
      ..write(obj.is24HourFormat)
      ..writeByte(5)
      ..write(obj.showNutritionInfo)
      ..writeByte(6)
      ..write(obj.languageCode)
      ..writeByte(7)
      ..write(obj.mealPreference)
      ..writeByte(8)
      ..write(obj.hasSelectedPreference);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserSettingsAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
