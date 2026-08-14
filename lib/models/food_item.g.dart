// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'food_item.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class FoodItemAdapter extends TypeAdapter<FoodItem> {
  @override
  final int typeId = 1;

  @override
  FoodItem read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return FoodItem(
      id: fields[0] as String,
      name: fields[1] as String,
      description: fields[2] as String?,
      isVegetarian: fields[3] as bool,
      isVegan: fields[4] as bool,
      isGlutenFree: fields[5] as bool,
      allergenInfo: fields[6] as String?,
      nutritionInfoId: fields[7] as String?,
      category: fields[8] as String? ?? 'Veg',
    );
  }

  @override
  void write(BinaryWriter writer, FoodItem obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.description)
      ..writeByte(3)
      ..write(obj.isVegetarian)
      ..writeByte(4)
      ..write(obj.isVegan)
      ..writeByte(5)
      ..write(obj.isGlutenFree)
      ..writeByte(6)
      ..write(obj.allergenInfo)
      ..writeByte(7)
      ..write(obj.nutritionInfoId)
      ..writeByte(8)
      ..write(obj.category);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FoodItemAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
