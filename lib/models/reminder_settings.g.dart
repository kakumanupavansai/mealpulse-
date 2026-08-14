// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reminder_settings.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ReminderOffsetAdapter extends TypeAdapter<ReminderOffset> {
  @override
  final int typeId = 4;

  @override
  ReminderOffset read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return ReminderOffset.fiveMinutes;
      case 1:
        return ReminderOffset.tenMinutes;
      case 2:
        return ReminderOffset.fifteenMinutes;
      case 3:
        return ReminderOffset.thirtyMinutes;
      case 4:
        return ReminderOffset.oneHour;
      default:
        return ReminderOffset.fifteenMinutes;
    }
  }

  @override
  void write(BinaryWriter writer, ReminderOffset obj) {
    switch (obj) {
      case ReminderOffset.fiveMinutes:
        writer.writeByte(0);
        break;
      case ReminderOffset.tenMinutes:
        writer.writeByte(1);
        break;
      case ReminderOffset.fifteenMinutes:
        writer.writeByte(2);
        break;
      case ReminderOffset.thirtyMinutes:
        writer.writeByte(3);
        break;
      case ReminderOffset.oneHour:
        writer.writeByte(4);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReminderOffsetAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class ReminderSettingsAdapter extends TypeAdapter<ReminderSettings> {
  @override
  final int typeId = 5;

  @override
  ReminderSettings read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ReminderSettings(
      breakfastEnabled: fields[0] as bool,
      lunchEnabled: fields[1] as bool,
      snacksEnabled: fields[2] as bool,
      dinnerEnabled: fields[3] as bool,
      offset: fields[4] as ReminderOffset,
      soundName: fields[5] as String,
      vibrationEnabled: fields[6] as bool,
      breakfastStartOffset: fields[7] == null ? 15 : fields[7] as int,
      breakfastEndOffset: fields[8] == null ? -1 : fields[8] as int,
      lunchStartOffset: fields[9] == null ? 15 : fields[9] as int,
      lunchEndOffset: fields[10] == null ? -1 : fields[10] as int,
      snacksStartOffset: fields[11] == null ? 15 : fields[11] as int,
      snacksEndOffset: fields[12] == null ? -1 : fields[12] as int,
      dinnerStartOffset: fields[13] == null ? 15 : fields[13] as int,
      dinnerEndOffset: fields[14] == null ? -1 : fields[14] as int,
    );
  }

  @override
  void write(BinaryWriter writer, ReminderSettings obj) {
    writer
      ..writeByte(15)
      ..writeByte(0)
      ..write(obj.breakfastEnabled)
      ..writeByte(1)
      ..write(obj.lunchEnabled)
      ..writeByte(2)
      ..write(obj.snacksEnabled)
      ..writeByte(3)
      ..write(obj.dinnerEnabled)
      ..writeByte(4)
      ..write(obj.offset)
      ..writeByte(5)
      ..write(obj.soundName)
      ..writeByte(6)
      ..write(obj.vibrationEnabled)
      ..writeByte(7)
      ..write(obj.breakfastStartOffset)
      ..writeByte(8)
      ..write(obj.breakfastEndOffset)
      ..writeByte(9)
      ..write(obj.lunchStartOffset)
      ..writeByte(10)
      ..write(obj.lunchEndOffset)
      ..writeByte(11)
      ..write(obj.snacksStartOffset)
      ..writeByte(12)
      ..write(obj.snacksEndOffset)
      ..writeByte(13)
      ..write(obj.dinnerStartOffset)
      ..writeByte(14)
      ..write(obj.dinnerEndOffset);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReminderSettingsAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
