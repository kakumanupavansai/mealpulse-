// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'daily_menu.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DailyMenuAdapter extends TypeAdapter<DailyMenu> {
  @override
  final int typeId = 3;

  @override
  DailyMenu read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DailyMenu(
      date: fields[0] as String,
      meals: (fields[1] as List).cast<Meal>(),
      isHoliday: fields[2] as bool,
      holidayName: fields[3] as String?,
      specialNote: fields[4] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, DailyMenu obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.date)
      ..writeByte(1)
      ..write(obj.meals)
      ..writeByte(2)
      ..write(obj.isHoliday)
      ..writeByte(3)
      ..write(obj.holidayName)
      ..writeByte(4)
      ..write(obj.specialNote);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DailyMenuAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
