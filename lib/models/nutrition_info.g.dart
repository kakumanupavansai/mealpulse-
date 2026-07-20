// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'nutrition_info.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class NutritionInfoAdapter extends TypeAdapter<NutritionInfo> {
  @override
  final int typeId = 6;

  @override
  NutritionInfo read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return NutritionInfo(
      id: fields[0] as String,
      servingSize: fields[1] as String,
      calories: fields[2] as double?,
      proteinGrams: fields[3] as double?,
      carbsGrams: fields[4] as double?,
      fatGrams: fields[5] as double?,
      fiberGrams: fields[6] as double?,
      sodiumMg: fields[7] as double?,
    );
  }

  @override
  void write(BinaryWriter writer, NutritionInfo obj) {
    writer
      ..writeByte(8)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.servingSize)
      ..writeByte(2)
      ..write(obj.calories)
      ..writeByte(3)
      ..write(obj.proteinGrams)
      ..writeByte(4)
      ..write(obj.carbsGrams)
      ..writeByte(5)
      ..write(obj.fatGrams)
      ..writeByte(6)
      ..write(obj.fiberGrams)
      ..writeByte(7)
      ..write(obj.sodiumMg);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NutritionInfoAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
