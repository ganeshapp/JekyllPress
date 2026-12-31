// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_draft.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class LocalDraftAdapter extends TypeAdapter<LocalDraft> {
  @override
  final int typeId = 2;

  @override
  LocalDraft read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return LocalDraft(
      id: fields[0] as String,
      title: fields[1] as String,
      bodyContent: fields[2] as String,
      lastModified: fields[3] as DateTime,
      createdAt: fields[4] as DateTime,
      originalSha: fields[5] as String?,
      originalFileName: fields[6] as String?,
      originalDate: fields[7] as String?,
      originalFrontmatter: fields[8] as String?,
      originalFilePath: fields[9] as String?,
      publishDate: fields[10] as DateTime?,
      layout: fields[11] as String?,
      categories: (fields[12] as List?)?.cast<String>(),
      tags: (fields[13] as List?)?.cast<String>(),
      frontmatterEdited: fields[14] == null ? false : fields[14] as bool,
      siteFields: (fields[15] as Map?)?.cast<String, String>(),
    );
  }

  @override
  void write(BinaryWriter writer, LocalDraft obj) {
    writer
      ..writeByte(16)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.title)
      ..writeByte(2)
      ..write(obj.bodyContent)
      ..writeByte(3)
      ..write(obj.lastModified)
      ..writeByte(4)
      ..write(obj.createdAt)
      ..writeByte(5)
      ..write(obj.originalSha)
      ..writeByte(6)
      ..write(obj.originalFileName)
      ..writeByte(7)
      ..write(obj.originalDate)
      ..writeByte(8)
      ..write(obj.originalFrontmatter)
      ..writeByte(9)
      ..write(obj.originalFilePath)
      ..writeByte(10)
      ..write(obj.publishDate)
      ..writeByte(11)
      ..write(obj.layout)
      ..writeByte(12)
      ..write(obj.categories)
      ..writeByte(13)
      ..write(obj.tags)
      ..writeByte(14)
      ..write(obj.frontmatterEdited)
      ..writeByte(15)
      ..write(obj.siteFields);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LocalDraftAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
