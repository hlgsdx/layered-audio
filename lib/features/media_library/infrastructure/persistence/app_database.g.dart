// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ProjectsTable extends Projects with TableInfo<$ProjectsTable, Project> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProjectsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _masterVolumeMeta = const VerificationMeta(
    'masterVolume',
  );
  @override
  late final GeneratedColumn<double> masterVolume = GeneratedColumn<double>(
    'master_volume',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1.0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastOpenedAtMeta = const VerificationMeta(
    'lastOpenedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastOpenedAt = GeneratedColumn<DateTime>(
    'last_opened_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    masterVolume,
    createdAt,
    updatedAt,
    lastOpenedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'projects';
  @override
  VerificationContext validateIntegrity(
    Insertable<Project> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('master_volume')) {
      context.handle(
        _masterVolumeMeta,
        masterVolume.isAcceptableOrUnknown(
          data['master_volume']!,
          _masterVolumeMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('last_opened_at')) {
      context.handle(
        _lastOpenedAtMeta,
        lastOpenedAt.isAcceptableOrUnknown(
          data['last_opened_at']!,
          _lastOpenedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastOpenedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Project map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Project(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      masterVolume: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}master_volume'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      lastOpenedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_opened_at'],
      )!,
    );
  }

  @override
  $ProjectsTable createAlias(String alias) {
    return $ProjectsTable(attachedDatabase, alias);
  }
}

class Project extends DataClass implements Insertable<Project> {
  final String id;
  final String title;
  final double masterVolume;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime lastOpenedAt;
  const Project({
    required this.id,
    required this.title,
    required this.masterVolume,
    required this.createdAt,
    required this.updatedAt,
    required this.lastOpenedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['master_volume'] = Variable<double>(masterVolume);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['last_opened_at'] = Variable<DateTime>(lastOpenedAt);
    return map;
  }

  ProjectsCompanion toCompanion(bool nullToAbsent) {
    return ProjectsCompanion(
      id: Value(id),
      title: Value(title),
      masterVolume: Value(masterVolume),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      lastOpenedAt: Value(lastOpenedAt),
    );
  }

  factory Project.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Project(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      masterVolume: serializer.fromJson<double>(json['masterVolume']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      lastOpenedAt: serializer.fromJson<DateTime>(json['lastOpenedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'masterVolume': serializer.toJson<double>(masterVolume),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'lastOpenedAt': serializer.toJson<DateTime>(lastOpenedAt),
    };
  }

  Project copyWith({
    String? id,
    String? title,
    double? masterVolume,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? lastOpenedAt,
  }) => Project(
    id: id ?? this.id,
    title: title ?? this.title,
    masterVolume: masterVolume ?? this.masterVolume,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
  );
  Project copyWithCompanion(ProjectsCompanion data) {
    return Project(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      masterVolume: data.masterVolume.present
          ? data.masterVolume.value
          : this.masterVolume,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      lastOpenedAt: data.lastOpenedAt.present
          ? data.lastOpenedAt.value
          : this.lastOpenedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Project(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('masterVolume: $masterVolume, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('lastOpenedAt: $lastOpenedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, title, masterVolume, createdAt, updatedAt, lastOpenedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Project &&
          other.id == this.id &&
          other.title == this.title &&
          other.masterVolume == this.masterVolume &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.lastOpenedAt == this.lastOpenedAt);
}

class ProjectsCompanion extends UpdateCompanion<Project> {
  final Value<String> id;
  final Value<String> title;
  final Value<double> masterVolume;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime> lastOpenedAt;
  final Value<int> rowid;
  const ProjectsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.masterVolume = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.lastOpenedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProjectsCompanion.insert({
    required String id,
    required String title,
    this.masterVolume = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    required DateTime lastOpenedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       lastOpenedAt = Value(lastOpenedAt);
  static Insertable<Project> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<double>? masterVolume,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? lastOpenedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (masterVolume != null) 'master_volume': masterVolume,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (lastOpenedAt != null) 'last_opened_at': lastOpenedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProjectsCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<double>? masterVolume,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime>? lastOpenedAt,
    Value<int>? rowid,
  }) {
    return ProjectsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      masterVolume: masterVolume ?? this.masterVolume,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (masterVolume.present) {
      map['master_volume'] = Variable<double>(masterVolume.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (lastOpenedAt.present) {
      map['last_opened_at'] = Variable<DateTime>(lastOpenedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProjectsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('masterVolume: $masterVolume, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('lastOpenedAt: $lastOpenedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MediaAssetsTable extends MediaAssets
    with TableInfo<$MediaAssetsTable, MediaAsset> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MediaAssetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _managedLocatorMeta = const VerificationMeta(
    'managedLocator',
  );
  @override
  late final GeneratedColumn<String> managedLocator = GeneratedColumn<String>(
    'managed_locator',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalNameMeta = const VerificationMeta(
    'originalName',
  );
  @override
  late final GeneratedColumn<String> originalName = GeneratedColumn<String>(
    'original_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extensionMeta = const VerificationMeta(
    'extension',
  );
  @override
  late final GeneratedColumn<String> extension = GeneratedColumn<String>(
    'extension',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mimeTypeMeta = const VerificationMeta(
    'mimeType',
  );
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
    'mime_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _byteSizeMeta = const VerificationMeta(
    'byteSize',
  );
  @override
  late final GeneratedColumn<int> byteSize = GeneratedColumn<int>(
    'byte_size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalModifiedAtMeta =
      const VerificationMeta('originalModifiedAt');
  @override
  late final GeneratedColumn<DateTime> originalModifiedAt =
      GeneratedColumn<DateTime>(
        'original_modified_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _importedAtMeta = const VerificationMeta(
    'importedAt',
  );
  @override
  late final GeneratedColumn<DateTime> importedAt = GeneratedColumn<DateTime>(
    'imported_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _knownDurationMillisMeta =
      const VerificationMeta('knownDurationMillis');
  @override
  late final GeneratedColumn<int> knownDurationMillis = GeneratedColumn<int>(
    'known_duration_millis',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cleanupStateMeta = const VerificationMeta(
    'cleanupState',
  );
  @override
  late final GeneratedColumn<String> cleanupState = GeneratedColumn<String>(
    'cleanup_state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('available'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    managedLocator,
    originalName,
    extension,
    mimeType,
    byteSize,
    originalModifiedAt,
    importedAt,
    knownDurationMillis,
    cleanupState,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'media_assets';
  @override
  VerificationContext validateIntegrity(
    Insertable<MediaAsset> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('managed_locator')) {
      context.handle(
        _managedLocatorMeta,
        managedLocator.isAcceptableOrUnknown(
          data['managed_locator']!,
          _managedLocatorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_managedLocatorMeta);
    }
    if (data.containsKey('original_name')) {
      context.handle(
        _originalNameMeta,
        originalName.isAcceptableOrUnknown(
          data['original_name']!,
          _originalNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originalNameMeta);
    }
    if (data.containsKey('extension')) {
      context.handle(
        _extensionMeta,
        extension.isAcceptableOrUnknown(data['extension']!, _extensionMeta),
      );
    } else if (isInserting) {
      context.missing(_extensionMeta);
    }
    if (data.containsKey('mime_type')) {
      context.handle(
        _mimeTypeMeta,
        mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta),
      );
    }
    if (data.containsKey('byte_size')) {
      context.handle(
        _byteSizeMeta,
        byteSize.isAcceptableOrUnknown(data['byte_size']!, _byteSizeMeta),
      );
    } else if (isInserting) {
      context.missing(_byteSizeMeta);
    }
    if (data.containsKey('original_modified_at')) {
      context.handle(
        _originalModifiedAtMeta,
        originalModifiedAt.isAcceptableOrUnknown(
          data['original_modified_at']!,
          _originalModifiedAtMeta,
        ),
      );
    }
    if (data.containsKey('imported_at')) {
      context.handle(
        _importedAtMeta,
        importedAt.isAcceptableOrUnknown(data['imported_at']!, _importedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_importedAtMeta);
    }
    if (data.containsKey('known_duration_millis')) {
      context.handle(
        _knownDurationMillisMeta,
        knownDurationMillis.isAcceptableOrUnknown(
          data['known_duration_millis']!,
          _knownDurationMillisMeta,
        ),
      );
    }
    if (data.containsKey('cleanup_state')) {
      context.handle(
        _cleanupStateMeta,
        cleanupState.isAcceptableOrUnknown(
          data['cleanup_state']!,
          _cleanupStateMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MediaAsset map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MediaAsset(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      managedLocator: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}managed_locator'],
      )!,
      originalName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_name'],
      )!,
      extension: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}extension'],
      )!,
      mimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime_type'],
      ),
      byteSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}byte_size'],
      )!,
      originalModifiedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}original_modified_at'],
      ),
      importedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}imported_at'],
      )!,
      knownDurationMillis: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}known_duration_millis'],
      ),
      cleanupState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cleanup_state'],
      )!,
    );
  }

  @override
  $MediaAssetsTable createAlias(String alias) {
    return $MediaAssetsTable(attachedDatabase, alias);
  }
}

class MediaAsset extends DataClass implements Insertable<MediaAsset> {
  final String id;
  final String managedLocator;
  final String originalName;
  final String extension;
  final String? mimeType;
  final int byteSize;
  final DateTime? originalModifiedAt;
  final DateTime importedAt;
  final int? knownDurationMillis;
  final String cleanupState;
  const MediaAsset({
    required this.id,
    required this.managedLocator,
    required this.originalName,
    required this.extension,
    this.mimeType,
    required this.byteSize,
    this.originalModifiedAt,
    required this.importedAt,
    this.knownDurationMillis,
    required this.cleanupState,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['managed_locator'] = Variable<String>(managedLocator);
    map['original_name'] = Variable<String>(originalName);
    map['extension'] = Variable<String>(extension);
    if (!nullToAbsent || mimeType != null) {
      map['mime_type'] = Variable<String>(mimeType);
    }
    map['byte_size'] = Variable<int>(byteSize);
    if (!nullToAbsent || originalModifiedAt != null) {
      map['original_modified_at'] = Variable<DateTime>(originalModifiedAt);
    }
    map['imported_at'] = Variable<DateTime>(importedAt);
    if (!nullToAbsent || knownDurationMillis != null) {
      map['known_duration_millis'] = Variable<int>(knownDurationMillis);
    }
    map['cleanup_state'] = Variable<String>(cleanupState);
    return map;
  }

  MediaAssetsCompanion toCompanion(bool nullToAbsent) {
    return MediaAssetsCompanion(
      id: Value(id),
      managedLocator: Value(managedLocator),
      originalName: Value(originalName),
      extension: Value(extension),
      mimeType: mimeType == null && nullToAbsent
          ? const Value.absent()
          : Value(mimeType),
      byteSize: Value(byteSize),
      originalModifiedAt: originalModifiedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(originalModifiedAt),
      importedAt: Value(importedAt),
      knownDurationMillis: knownDurationMillis == null && nullToAbsent
          ? const Value.absent()
          : Value(knownDurationMillis),
      cleanupState: Value(cleanupState),
    );
  }

  factory MediaAsset.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MediaAsset(
      id: serializer.fromJson<String>(json['id']),
      managedLocator: serializer.fromJson<String>(json['managedLocator']),
      originalName: serializer.fromJson<String>(json['originalName']),
      extension: serializer.fromJson<String>(json['extension']),
      mimeType: serializer.fromJson<String?>(json['mimeType']),
      byteSize: serializer.fromJson<int>(json['byteSize']),
      originalModifiedAt: serializer.fromJson<DateTime?>(
        json['originalModifiedAt'],
      ),
      importedAt: serializer.fromJson<DateTime>(json['importedAt']),
      knownDurationMillis: serializer.fromJson<int?>(
        json['knownDurationMillis'],
      ),
      cleanupState: serializer.fromJson<String>(json['cleanupState']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'managedLocator': serializer.toJson<String>(managedLocator),
      'originalName': serializer.toJson<String>(originalName),
      'extension': serializer.toJson<String>(extension),
      'mimeType': serializer.toJson<String?>(mimeType),
      'byteSize': serializer.toJson<int>(byteSize),
      'originalModifiedAt': serializer.toJson<DateTime?>(originalModifiedAt),
      'importedAt': serializer.toJson<DateTime>(importedAt),
      'knownDurationMillis': serializer.toJson<int?>(knownDurationMillis),
      'cleanupState': serializer.toJson<String>(cleanupState),
    };
  }

  MediaAsset copyWith({
    String? id,
    String? managedLocator,
    String? originalName,
    String? extension,
    Value<String?> mimeType = const Value.absent(),
    int? byteSize,
    Value<DateTime?> originalModifiedAt = const Value.absent(),
    DateTime? importedAt,
    Value<int?> knownDurationMillis = const Value.absent(),
    String? cleanupState,
  }) => MediaAsset(
    id: id ?? this.id,
    managedLocator: managedLocator ?? this.managedLocator,
    originalName: originalName ?? this.originalName,
    extension: extension ?? this.extension,
    mimeType: mimeType.present ? mimeType.value : this.mimeType,
    byteSize: byteSize ?? this.byteSize,
    originalModifiedAt: originalModifiedAt.present
        ? originalModifiedAt.value
        : this.originalModifiedAt,
    importedAt: importedAt ?? this.importedAt,
    knownDurationMillis: knownDurationMillis.present
        ? knownDurationMillis.value
        : this.knownDurationMillis,
    cleanupState: cleanupState ?? this.cleanupState,
  );
  MediaAsset copyWithCompanion(MediaAssetsCompanion data) {
    return MediaAsset(
      id: data.id.present ? data.id.value : this.id,
      managedLocator: data.managedLocator.present
          ? data.managedLocator.value
          : this.managedLocator,
      originalName: data.originalName.present
          ? data.originalName.value
          : this.originalName,
      extension: data.extension.present ? data.extension.value : this.extension,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      byteSize: data.byteSize.present ? data.byteSize.value : this.byteSize,
      originalModifiedAt: data.originalModifiedAt.present
          ? data.originalModifiedAt.value
          : this.originalModifiedAt,
      importedAt: data.importedAt.present
          ? data.importedAt.value
          : this.importedAt,
      knownDurationMillis: data.knownDurationMillis.present
          ? data.knownDurationMillis.value
          : this.knownDurationMillis,
      cleanupState: data.cleanupState.present
          ? data.cleanupState.value
          : this.cleanupState,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MediaAsset(')
          ..write('id: $id, ')
          ..write('managedLocator: $managedLocator, ')
          ..write('originalName: $originalName, ')
          ..write('extension: $extension, ')
          ..write('mimeType: $mimeType, ')
          ..write('byteSize: $byteSize, ')
          ..write('originalModifiedAt: $originalModifiedAt, ')
          ..write('importedAt: $importedAt, ')
          ..write('knownDurationMillis: $knownDurationMillis, ')
          ..write('cleanupState: $cleanupState')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    managedLocator,
    originalName,
    extension,
    mimeType,
    byteSize,
    originalModifiedAt,
    importedAt,
    knownDurationMillis,
    cleanupState,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MediaAsset &&
          other.id == this.id &&
          other.managedLocator == this.managedLocator &&
          other.originalName == this.originalName &&
          other.extension == this.extension &&
          other.mimeType == this.mimeType &&
          other.byteSize == this.byteSize &&
          other.originalModifiedAt == this.originalModifiedAt &&
          other.importedAt == this.importedAt &&
          other.knownDurationMillis == this.knownDurationMillis &&
          other.cleanupState == this.cleanupState);
}

class MediaAssetsCompanion extends UpdateCompanion<MediaAsset> {
  final Value<String> id;
  final Value<String> managedLocator;
  final Value<String> originalName;
  final Value<String> extension;
  final Value<String?> mimeType;
  final Value<int> byteSize;
  final Value<DateTime?> originalModifiedAt;
  final Value<DateTime> importedAt;
  final Value<int?> knownDurationMillis;
  final Value<String> cleanupState;
  final Value<int> rowid;
  const MediaAssetsCompanion({
    this.id = const Value.absent(),
    this.managedLocator = const Value.absent(),
    this.originalName = const Value.absent(),
    this.extension = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.byteSize = const Value.absent(),
    this.originalModifiedAt = const Value.absent(),
    this.importedAt = const Value.absent(),
    this.knownDurationMillis = const Value.absent(),
    this.cleanupState = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MediaAssetsCompanion.insert({
    required String id,
    required String managedLocator,
    required String originalName,
    required String extension,
    this.mimeType = const Value.absent(),
    required int byteSize,
    this.originalModifiedAt = const Value.absent(),
    required DateTime importedAt,
    this.knownDurationMillis = const Value.absent(),
    this.cleanupState = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       managedLocator = Value(managedLocator),
       originalName = Value(originalName),
       extension = Value(extension),
       byteSize = Value(byteSize),
       importedAt = Value(importedAt);
  static Insertable<MediaAsset> custom({
    Expression<String>? id,
    Expression<String>? managedLocator,
    Expression<String>? originalName,
    Expression<String>? extension,
    Expression<String>? mimeType,
    Expression<int>? byteSize,
    Expression<DateTime>? originalModifiedAt,
    Expression<DateTime>? importedAt,
    Expression<int>? knownDurationMillis,
    Expression<String>? cleanupState,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (managedLocator != null) 'managed_locator': managedLocator,
      if (originalName != null) 'original_name': originalName,
      if (extension != null) 'extension': extension,
      if (mimeType != null) 'mime_type': mimeType,
      if (byteSize != null) 'byte_size': byteSize,
      if (originalModifiedAt != null)
        'original_modified_at': originalModifiedAt,
      if (importedAt != null) 'imported_at': importedAt,
      if (knownDurationMillis != null)
        'known_duration_millis': knownDurationMillis,
      if (cleanupState != null) 'cleanup_state': cleanupState,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MediaAssetsCompanion copyWith({
    Value<String>? id,
    Value<String>? managedLocator,
    Value<String>? originalName,
    Value<String>? extension,
    Value<String?>? mimeType,
    Value<int>? byteSize,
    Value<DateTime?>? originalModifiedAt,
    Value<DateTime>? importedAt,
    Value<int?>? knownDurationMillis,
    Value<String>? cleanupState,
    Value<int>? rowid,
  }) {
    return MediaAssetsCompanion(
      id: id ?? this.id,
      managedLocator: managedLocator ?? this.managedLocator,
      originalName: originalName ?? this.originalName,
      extension: extension ?? this.extension,
      mimeType: mimeType ?? this.mimeType,
      byteSize: byteSize ?? this.byteSize,
      originalModifiedAt: originalModifiedAt ?? this.originalModifiedAt,
      importedAt: importedAt ?? this.importedAt,
      knownDurationMillis: knownDurationMillis ?? this.knownDurationMillis,
      cleanupState: cleanupState ?? this.cleanupState,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (managedLocator.present) {
      map['managed_locator'] = Variable<String>(managedLocator.value);
    }
    if (originalName.present) {
      map['original_name'] = Variable<String>(originalName.value);
    }
    if (extension.present) {
      map['extension'] = Variable<String>(extension.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (byteSize.present) {
      map['byte_size'] = Variable<int>(byteSize.value);
    }
    if (originalModifiedAt.present) {
      map['original_modified_at'] = Variable<DateTime>(
        originalModifiedAt.value,
      );
    }
    if (importedAt.present) {
      map['imported_at'] = Variable<DateTime>(importedAt.value);
    }
    if (knownDurationMillis.present) {
      map['known_duration_millis'] = Variable<int>(knownDurationMillis.value);
    }
    if (cleanupState.present) {
      map['cleanup_state'] = Variable<String>(cleanupState.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MediaAssetsCompanion(')
          ..write('id: $id, ')
          ..write('managedLocator: $managedLocator, ')
          ..write('originalName: $originalName, ')
          ..write('extension: $extension, ')
          ..write('mimeType: $mimeType, ')
          ..write('byteSize: $byteSize, ')
          ..write('originalModifiedAt: $originalModifiedAt, ')
          ..write('importedAt: $importedAt, ')
          ..write('knownDurationMillis: $knownDurationMillis, ')
          ..write('cleanupState: $cleanupState, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProjectTracksTable extends ProjectTracks
    with TableInfo<$ProjectTracksTable, ProjectTrack> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProjectTracksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _projectIdMeta = const VerificationMeta(
    'projectId',
  );
  @override
  late final GeneratedColumn<String> projectId = GeneratedColumn<String>(
    'project_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES projects (id)',
    ),
  );
  static const VerificationMeta _mediaAssetIdMeta = const VerificationMeta(
    'mediaAssetId',
  );
  @override
  late final GeneratedColumn<String> mediaAssetId = GeneratedColumn<String>(
    'media_asset_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES media_assets (id)',
    ),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackOrderMeta = const VerificationMeta(
    'trackOrder',
  );
  @override
  late final GeneratedColumn<int> trackOrder = GeneratedColumn<int>(
    'track_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackVolumeMeta = const VerificationMeta(
    'trackVolume',
  );
  @override
  late final GeneratedColumn<double> trackVolume = GeneratedColumn<double>(
    'track_volume',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1.0),
  );
  static const VerificationMeta _mutedMeta = const VerificationMeta('muted');
  @override
  late final GeneratedColumn<bool> muted = GeneratedColumn<bool>(
    'muted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("muted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _savedPositionMillisMeta =
      const VerificationMeta('savedPositionMillis');
  @override
  late final GeneratedColumn<int> savedPositionMillis = GeneratedColumn<int>(
    'saved_position_millis',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _completedMeta = const VerificationMeta(
    'completed',
  );
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
    'completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    projectId,
    mediaAssetId,
    title,
    trackOrder,
    trackVolume,
    muted,
    savedPositionMillis,
    completed,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'project_tracks';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProjectTrack> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('project_id')) {
      context.handle(
        _projectIdMeta,
        projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta),
      );
    } else if (isInserting) {
      context.missing(_projectIdMeta);
    }
    if (data.containsKey('media_asset_id')) {
      context.handle(
        _mediaAssetIdMeta,
        mediaAssetId.isAcceptableOrUnknown(
          data['media_asset_id']!,
          _mediaAssetIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_mediaAssetIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('track_order')) {
      context.handle(
        _trackOrderMeta,
        trackOrder.isAcceptableOrUnknown(data['track_order']!, _trackOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_trackOrderMeta);
    }
    if (data.containsKey('track_volume')) {
      context.handle(
        _trackVolumeMeta,
        trackVolume.isAcceptableOrUnknown(
          data['track_volume']!,
          _trackVolumeMeta,
        ),
      );
    }
    if (data.containsKey('muted')) {
      context.handle(
        _mutedMeta,
        muted.isAcceptableOrUnknown(data['muted']!, _mutedMeta),
      );
    }
    if (data.containsKey('saved_position_millis')) {
      context.handle(
        _savedPositionMillisMeta,
        savedPositionMillis.isAcceptableOrUnknown(
          data['saved_position_millis']!,
          _savedPositionMillisMeta,
        ),
      );
    }
    if (data.containsKey('completed')) {
      context.handle(
        _completedMeta,
        completed.isAcceptableOrUnknown(data['completed']!, _completedMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {projectId, trackOrder},
  ];
  @override
  ProjectTrack map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProjectTrack(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      projectId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}project_id'],
      )!,
      mediaAssetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}media_asset_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      trackOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}track_order'],
      )!,
      trackVolume: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}track_volume'],
      )!,
      muted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}muted'],
      )!,
      savedPositionMillis: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}saved_position_millis'],
      )!,
      completed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}completed'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ProjectTracksTable createAlias(String alias) {
    return $ProjectTracksTable(attachedDatabase, alias);
  }
}

class ProjectTrack extends DataClass implements Insertable<ProjectTrack> {
  final String id;
  final String projectId;
  final String mediaAssetId;
  final String title;
  final int trackOrder;
  final double trackVolume;
  final bool muted;
  final int savedPositionMillis;
  final bool completed;
  final DateTime createdAt;
  final DateTime updatedAt;
  const ProjectTrack({
    required this.id,
    required this.projectId,
    required this.mediaAssetId,
    required this.title,
    required this.trackOrder,
    required this.trackVolume,
    required this.muted,
    required this.savedPositionMillis,
    required this.completed,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['project_id'] = Variable<String>(projectId);
    map['media_asset_id'] = Variable<String>(mediaAssetId);
    map['title'] = Variable<String>(title);
    map['track_order'] = Variable<int>(trackOrder);
    map['track_volume'] = Variable<double>(trackVolume);
    map['muted'] = Variable<bool>(muted);
    map['saved_position_millis'] = Variable<int>(savedPositionMillis);
    map['completed'] = Variable<bool>(completed);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ProjectTracksCompanion toCompanion(bool nullToAbsent) {
    return ProjectTracksCompanion(
      id: Value(id),
      projectId: Value(projectId),
      mediaAssetId: Value(mediaAssetId),
      title: Value(title),
      trackOrder: Value(trackOrder),
      trackVolume: Value(trackVolume),
      muted: Value(muted),
      savedPositionMillis: Value(savedPositionMillis),
      completed: Value(completed),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory ProjectTrack.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProjectTrack(
      id: serializer.fromJson<String>(json['id']),
      projectId: serializer.fromJson<String>(json['projectId']),
      mediaAssetId: serializer.fromJson<String>(json['mediaAssetId']),
      title: serializer.fromJson<String>(json['title']),
      trackOrder: serializer.fromJson<int>(json['trackOrder']),
      trackVolume: serializer.fromJson<double>(json['trackVolume']),
      muted: serializer.fromJson<bool>(json['muted']),
      savedPositionMillis: serializer.fromJson<int>(
        json['savedPositionMillis'],
      ),
      completed: serializer.fromJson<bool>(json['completed']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'projectId': serializer.toJson<String>(projectId),
      'mediaAssetId': serializer.toJson<String>(mediaAssetId),
      'title': serializer.toJson<String>(title),
      'trackOrder': serializer.toJson<int>(trackOrder),
      'trackVolume': serializer.toJson<double>(trackVolume),
      'muted': serializer.toJson<bool>(muted),
      'savedPositionMillis': serializer.toJson<int>(savedPositionMillis),
      'completed': serializer.toJson<bool>(completed),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  ProjectTrack copyWith({
    String? id,
    String? projectId,
    String? mediaAssetId,
    String? title,
    int? trackOrder,
    double? trackVolume,
    bool? muted,
    int? savedPositionMillis,
    bool? completed,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => ProjectTrack(
    id: id ?? this.id,
    projectId: projectId ?? this.projectId,
    mediaAssetId: mediaAssetId ?? this.mediaAssetId,
    title: title ?? this.title,
    trackOrder: trackOrder ?? this.trackOrder,
    trackVolume: trackVolume ?? this.trackVolume,
    muted: muted ?? this.muted,
    savedPositionMillis: savedPositionMillis ?? this.savedPositionMillis,
    completed: completed ?? this.completed,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ProjectTrack copyWithCompanion(ProjectTracksCompanion data) {
    return ProjectTrack(
      id: data.id.present ? data.id.value : this.id,
      projectId: data.projectId.present ? data.projectId.value : this.projectId,
      mediaAssetId: data.mediaAssetId.present
          ? data.mediaAssetId.value
          : this.mediaAssetId,
      title: data.title.present ? data.title.value : this.title,
      trackOrder: data.trackOrder.present
          ? data.trackOrder.value
          : this.trackOrder,
      trackVolume: data.trackVolume.present
          ? data.trackVolume.value
          : this.trackVolume,
      muted: data.muted.present ? data.muted.value : this.muted,
      savedPositionMillis: data.savedPositionMillis.present
          ? data.savedPositionMillis.value
          : this.savedPositionMillis,
      completed: data.completed.present ? data.completed.value : this.completed,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProjectTrack(')
          ..write('id: $id, ')
          ..write('projectId: $projectId, ')
          ..write('mediaAssetId: $mediaAssetId, ')
          ..write('title: $title, ')
          ..write('trackOrder: $trackOrder, ')
          ..write('trackVolume: $trackVolume, ')
          ..write('muted: $muted, ')
          ..write('savedPositionMillis: $savedPositionMillis, ')
          ..write('completed: $completed, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    projectId,
    mediaAssetId,
    title,
    trackOrder,
    trackVolume,
    muted,
    savedPositionMillis,
    completed,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProjectTrack &&
          other.id == this.id &&
          other.projectId == this.projectId &&
          other.mediaAssetId == this.mediaAssetId &&
          other.title == this.title &&
          other.trackOrder == this.trackOrder &&
          other.trackVolume == this.trackVolume &&
          other.muted == this.muted &&
          other.savedPositionMillis == this.savedPositionMillis &&
          other.completed == this.completed &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ProjectTracksCompanion extends UpdateCompanion<ProjectTrack> {
  final Value<String> id;
  final Value<String> projectId;
  final Value<String> mediaAssetId;
  final Value<String> title;
  final Value<int> trackOrder;
  final Value<double> trackVolume;
  final Value<bool> muted;
  final Value<int> savedPositionMillis;
  final Value<bool> completed;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ProjectTracksCompanion({
    this.id = const Value.absent(),
    this.projectId = const Value.absent(),
    this.mediaAssetId = const Value.absent(),
    this.title = const Value.absent(),
    this.trackOrder = const Value.absent(),
    this.trackVolume = const Value.absent(),
    this.muted = const Value.absent(),
    this.savedPositionMillis = const Value.absent(),
    this.completed = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProjectTracksCompanion.insert({
    required String id,
    required String projectId,
    required String mediaAssetId,
    required String title,
    required int trackOrder,
    this.trackVolume = const Value.absent(),
    this.muted = const Value.absent(),
    this.savedPositionMillis = const Value.absent(),
    this.completed = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       projectId = Value(projectId),
       mediaAssetId = Value(mediaAssetId),
       title = Value(title),
       trackOrder = Value(trackOrder),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<ProjectTrack> custom({
    Expression<String>? id,
    Expression<String>? projectId,
    Expression<String>? mediaAssetId,
    Expression<String>? title,
    Expression<int>? trackOrder,
    Expression<double>? trackVolume,
    Expression<bool>? muted,
    Expression<int>? savedPositionMillis,
    Expression<bool>? completed,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (projectId != null) 'project_id': projectId,
      if (mediaAssetId != null) 'media_asset_id': mediaAssetId,
      if (title != null) 'title': title,
      if (trackOrder != null) 'track_order': trackOrder,
      if (trackVolume != null) 'track_volume': trackVolume,
      if (muted != null) 'muted': muted,
      if (savedPositionMillis != null)
        'saved_position_millis': savedPositionMillis,
      if (completed != null) 'completed': completed,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProjectTracksCompanion copyWith({
    Value<String>? id,
    Value<String>? projectId,
    Value<String>? mediaAssetId,
    Value<String>? title,
    Value<int>? trackOrder,
    Value<double>? trackVolume,
    Value<bool>? muted,
    Value<int>? savedPositionMillis,
    Value<bool>? completed,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return ProjectTracksCompanion(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      mediaAssetId: mediaAssetId ?? this.mediaAssetId,
      title: title ?? this.title,
      trackOrder: trackOrder ?? this.trackOrder,
      trackVolume: trackVolume ?? this.trackVolume,
      muted: muted ?? this.muted,
      savedPositionMillis: savedPositionMillis ?? this.savedPositionMillis,
      completed: completed ?? this.completed,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (projectId.present) {
      map['project_id'] = Variable<String>(projectId.value);
    }
    if (mediaAssetId.present) {
      map['media_asset_id'] = Variable<String>(mediaAssetId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (trackOrder.present) {
      map['track_order'] = Variable<int>(trackOrder.value);
    }
    if (trackVolume.present) {
      map['track_volume'] = Variable<double>(trackVolume.value);
    }
    if (muted.present) {
      map['muted'] = Variable<bool>(muted.value);
    }
    if (savedPositionMillis.present) {
      map['saved_position_millis'] = Variable<int>(savedPositionMillis.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProjectTracksCompanion(')
          ..write('id: $id, ')
          ..write('projectId: $projectId, ')
          ..write('mediaAssetId: $mediaAssetId, ')
          ..write('title: $title, ')
          ..write('trackOrder: $trackOrder, ')
          ..write('trackVolume: $trackVolume, ')
          ..write('muted: $muted, ')
          ..write('savedPositionMillis: $savedPositionMillis, ')
          ..write('completed: $completed, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SchemaMetadataTable extends SchemaMetadata
    with TableInfo<$SchemaMetadataTable, SchemaMetadataData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SchemaMetadataTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _schemaVersionMeta = const VerificationMeta(
    'schemaVersion',
  );
  @override
  late final GeneratedColumn<int> schemaVersion = GeneratedColumn<int>(
    'schema_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _applicationVersionMeta =
      const VerificationMeta('applicationVersion');
  @override
  late final GeneratedColumn<String> applicationVersion =
      GeneratedColumn<String>(
        'application_version',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _migratedAtMeta = const VerificationMeta(
    'migratedAt',
  );
  @override
  late final GeneratedColumn<DateTime> migratedAt = GeneratedColumn<DateTime>(
    'migrated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    schemaVersion,
    applicationVersion,
    migratedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'schema_metadata';
  @override
  VerificationContext validateIntegrity(
    Insertable<SchemaMetadataData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('schema_version')) {
      context.handle(
        _schemaVersionMeta,
        schemaVersion.isAcceptableOrUnknown(
          data['schema_version']!,
          _schemaVersionMeta,
        ),
      );
    }
    if (data.containsKey('application_version')) {
      context.handle(
        _applicationVersionMeta,
        applicationVersion.isAcceptableOrUnknown(
          data['application_version']!,
          _applicationVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_applicationVersionMeta);
    }
    if (data.containsKey('migrated_at')) {
      context.handle(
        _migratedAtMeta,
        migratedAt.isAcceptableOrUnknown(data['migrated_at']!, _migratedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_migratedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {schemaVersion};
  @override
  SchemaMetadataData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SchemaMetadataData(
      schemaVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}schema_version'],
      )!,
      applicationVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}application_version'],
      )!,
      migratedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}migrated_at'],
      )!,
    );
  }

  @override
  $SchemaMetadataTable createAlias(String alias) {
    return $SchemaMetadataTable(attachedDatabase, alias);
  }
}

class SchemaMetadataData extends DataClass
    implements Insertable<SchemaMetadataData> {
  final int schemaVersion;
  final String applicationVersion;
  final DateTime migratedAt;
  const SchemaMetadataData({
    required this.schemaVersion,
    required this.applicationVersion,
    required this.migratedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['schema_version'] = Variable<int>(schemaVersion);
    map['application_version'] = Variable<String>(applicationVersion);
    map['migrated_at'] = Variable<DateTime>(migratedAt);
    return map;
  }

  SchemaMetadataCompanion toCompanion(bool nullToAbsent) {
    return SchemaMetadataCompanion(
      schemaVersion: Value(schemaVersion),
      applicationVersion: Value(applicationVersion),
      migratedAt: Value(migratedAt),
    );
  }

  factory SchemaMetadataData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SchemaMetadataData(
      schemaVersion: serializer.fromJson<int>(json['schemaVersion']),
      applicationVersion: serializer.fromJson<String>(
        json['applicationVersion'],
      ),
      migratedAt: serializer.fromJson<DateTime>(json['migratedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'schemaVersion': serializer.toJson<int>(schemaVersion),
      'applicationVersion': serializer.toJson<String>(applicationVersion),
      'migratedAt': serializer.toJson<DateTime>(migratedAt),
    };
  }

  SchemaMetadataData copyWith({
    int? schemaVersion,
    String? applicationVersion,
    DateTime? migratedAt,
  }) => SchemaMetadataData(
    schemaVersion: schemaVersion ?? this.schemaVersion,
    applicationVersion: applicationVersion ?? this.applicationVersion,
    migratedAt: migratedAt ?? this.migratedAt,
  );
  SchemaMetadataData copyWithCompanion(SchemaMetadataCompanion data) {
    return SchemaMetadataData(
      schemaVersion: data.schemaVersion.present
          ? data.schemaVersion.value
          : this.schemaVersion,
      applicationVersion: data.applicationVersion.present
          ? data.applicationVersion.value
          : this.applicationVersion,
      migratedAt: data.migratedAt.present
          ? data.migratedAt.value
          : this.migratedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SchemaMetadataData(')
          ..write('schemaVersion: $schemaVersion, ')
          ..write('applicationVersion: $applicationVersion, ')
          ..write('migratedAt: $migratedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(schemaVersion, applicationVersion, migratedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SchemaMetadataData &&
          other.schemaVersion == this.schemaVersion &&
          other.applicationVersion == this.applicationVersion &&
          other.migratedAt == this.migratedAt);
}

class SchemaMetadataCompanion extends UpdateCompanion<SchemaMetadataData> {
  final Value<int> schemaVersion;
  final Value<String> applicationVersion;
  final Value<DateTime> migratedAt;
  const SchemaMetadataCompanion({
    this.schemaVersion = const Value.absent(),
    this.applicationVersion = const Value.absent(),
    this.migratedAt = const Value.absent(),
  });
  SchemaMetadataCompanion.insert({
    this.schemaVersion = const Value.absent(),
    required String applicationVersion,
    required DateTime migratedAt,
  }) : applicationVersion = Value(applicationVersion),
       migratedAt = Value(migratedAt);
  static Insertable<SchemaMetadataData> custom({
    Expression<int>? schemaVersion,
    Expression<String>? applicationVersion,
    Expression<DateTime>? migratedAt,
  }) {
    return RawValuesInsertable({
      if (schemaVersion != null) 'schema_version': schemaVersion,
      if (applicationVersion != null) 'application_version': applicationVersion,
      if (migratedAt != null) 'migrated_at': migratedAt,
    });
  }

  SchemaMetadataCompanion copyWith({
    Value<int>? schemaVersion,
    Value<String>? applicationVersion,
    Value<DateTime>? migratedAt,
  }) {
    return SchemaMetadataCompanion(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      applicationVersion: applicationVersion ?? this.applicationVersion,
      migratedAt: migratedAt ?? this.migratedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (schemaVersion.present) {
      map['schema_version'] = Variable<int>(schemaVersion.value);
    }
    if (applicationVersion.present) {
      map['application_version'] = Variable<String>(applicationVersion.value);
    }
    if (migratedAt.present) {
      map['migrated_at'] = Variable<DateTime>(migratedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SchemaMetadataCompanion(')
          ..write('schemaVersion: $schemaVersion, ')
          ..write('applicationVersion: $applicationVersion, ')
          ..write('migratedAt: $migratedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ProjectsTable projects = $ProjectsTable(this);
  late final $MediaAssetsTable mediaAssets = $MediaAssetsTable(this);
  late final $ProjectTracksTable projectTracks = $ProjectTracksTable(this);
  late final $SchemaMetadataTable schemaMetadata = $SchemaMetadataTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    projects,
    mediaAssets,
    projectTracks,
    schemaMetadata,
  ];
}

typedef $$ProjectsTableCreateCompanionBuilder =
    ProjectsCompanion Function({
      required String id,
      required String title,
      Value<double> masterVolume,
      required DateTime createdAt,
      required DateTime updatedAt,
      required DateTime lastOpenedAt,
      Value<int> rowid,
    });
typedef $$ProjectsTableUpdateCompanionBuilder =
    ProjectsCompanion Function({
      Value<String> id,
      Value<String> title,
      Value<double> masterVolume,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<DateTime> lastOpenedAt,
      Value<int> rowid,
    });

final class $$ProjectsTableReferences
    extends BaseReferences<_$AppDatabase, $ProjectsTable, Project> {
  $$ProjectsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ProjectTracksTable, List<ProjectTrack>>
  _projectTracksRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.projectTracks,
    aliasName: $_aliasNameGenerator(db.projects.id, db.projectTracks.projectId),
  );

  $$ProjectTracksTableProcessedTableManager get projectTracksRefs {
    final manager = $$ProjectTracksTableTableManager(
      $_db,
      $_db.projectTracks,
    ).filter((f) => f.projectId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_projectTracksRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ProjectsTableFilterComposer
    extends Composer<_$AppDatabase, $ProjectsTable> {
  $$ProjectsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get masterVolume => $composableBuilder(
    column: $table.masterVolume,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastOpenedAt => $composableBuilder(
    column: $table.lastOpenedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> projectTracksRefs(
    Expression<bool> Function($$ProjectTracksTableFilterComposer f) f,
  ) {
    final $$ProjectTracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.projectTracks,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectTracksTableFilterComposer(
            $db: $db,
            $table: $db.projectTracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ProjectsTableOrderingComposer
    extends Composer<_$AppDatabase, $ProjectsTable> {
  $$ProjectsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get masterVolume => $composableBuilder(
    column: $table.masterVolume,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastOpenedAt => $composableBuilder(
    column: $table.lastOpenedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProjectsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProjectsTable> {
  $$ProjectsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<double> get masterVolume => $composableBuilder(
    column: $table.masterVolume,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastOpenedAt => $composableBuilder(
    column: $table.lastOpenedAt,
    builder: (column) => column,
  );

  Expression<T> projectTracksRefs<T extends Object>(
    Expression<T> Function($$ProjectTracksTableAnnotationComposer a) f,
  ) {
    final $$ProjectTracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.projectTracks,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectTracksTableAnnotationComposer(
            $db: $db,
            $table: $db.projectTracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ProjectsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProjectsTable,
          Project,
          $$ProjectsTableFilterComposer,
          $$ProjectsTableOrderingComposer,
          $$ProjectsTableAnnotationComposer,
          $$ProjectsTableCreateCompanionBuilder,
          $$ProjectsTableUpdateCompanionBuilder,
          (Project, $$ProjectsTableReferences),
          Project,
          PrefetchHooks Function({bool projectTracksRefs})
        > {
  $$ProjectsTableTableManager(_$AppDatabase db, $ProjectsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProjectsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProjectsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProjectsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<double> masterVolume = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime> lastOpenedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProjectsCompanion(
                id: id,
                title: title,
                masterVolume: masterVolume,
                createdAt: createdAt,
                updatedAt: updatedAt,
                lastOpenedAt: lastOpenedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                Value<double> masterVolume = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                required DateTime lastOpenedAt,
                Value<int> rowid = const Value.absent(),
              }) => ProjectsCompanion.insert(
                id: id,
                title: title,
                masterVolume: masterVolume,
                createdAt: createdAt,
                updatedAt: updatedAt,
                lastOpenedAt: lastOpenedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ProjectsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({projectTracksRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (projectTracksRefs) db.projectTracks,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (projectTracksRefs)
                    await $_getPrefetchedData<
                      Project,
                      $ProjectsTable,
                      ProjectTrack
                    >(
                      currentTable: table,
                      referencedTable: $$ProjectsTableReferences
                          ._projectTracksRefsTable(db),
                      managerFromTypedResult: (p0) => $$ProjectsTableReferences(
                        db,
                        table,
                        p0,
                      ).projectTracksRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.projectId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ProjectsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProjectsTable,
      Project,
      $$ProjectsTableFilterComposer,
      $$ProjectsTableOrderingComposer,
      $$ProjectsTableAnnotationComposer,
      $$ProjectsTableCreateCompanionBuilder,
      $$ProjectsTableUpdateCompanionBuilder,
      (Project, $$ProjectsTableReferences),
      Project,
      PrefetchHooks Function({bool projectTracksRefs})
    >;
typedef $$MediaAssetsTableCreateCompanionBuilder =
    MediaAssetsCompanion Function({
      required String id,
      required String managedLocator,
      required String originalName,
      required String extension,
      Value<String?> mimeType,
      required int byteSize,
      Value<DateTime?> originalModifiedAt,
      required DateTime importedAt,
      Value<int?> knownDurationMillis,
      Value<String> cleanupState,
      Value<int> rowid,
    });
typedef $$MediaAssetsTableUpdateCompanionBuilder =
    MediaAssetsCompanion Function({
      Value<String> id,
      Value<String> managedLocator,
      Value<String> originalName,
      Value<String> extension,
      Value<String?> mimeType,
      Value<int> byteSize,
      Value<DateTime?> originalModifiedAt,
      Value<DateTime> importedAt,
      Value<int?> knownDurationMillis,
      Value<String> cleanupState,
      Value<int> rowid,
    });

final class $$MediaAssetsTableReferences
    extends BaseReferences<_$AppDatabase, $MediaAssetsTable, MediaAsset> {
  $$MediaAssetsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ProjectTracksTable, List<ProjectTrack>>
  _projectTracksRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.projectTracks,
    aliasName: $_aliasNameGenerator(
      db.mediaAssets.id,
      db.projectTracks.mediaAssetId,
    ),
  );

  $$ProjectTracksTableProcessedTableManager get projectTracksRefs {
    final manager = $$ProjectTracksTableTableManager(
      $_db,
      $_db.projectTracks,
    ).filter((f) => f.mediaAssetId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_projectTracksRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$MediaAssetsTableFilterComposer
    extends Composer<_$AppDatabase, $MediaAssetsTable> {
  $$MediaAssetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get managedLocator => $composableBuilder(
    column: $table.managedLocator,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originalName => $composableBuilder(
    column: $table.originalName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extension => $composableBuilder(
    column: $table.extension,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get byteSize => $composableBuilder(
    column: $table.byteSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get originalModifiedAt => $composableBuilder(
    column: $table.originalModifiedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get knownDurationMillis => $composableBuilder(
    column: $table.knownDurationMillis,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cleanupState => $composableBuilder(
    column: $table.cleanupState,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> projectTracksRefs(
    Expression<bool> Function($$ProjectTracksTableFilterComposer f) f,
  ) {
    final $$ProjectTracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.projectTracks,
      getReferencedColumn: (t) => t.mediaAssetId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectTracksTableFilterComposer(
            $db: $db,
            $table: $db.projectTracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MediaAssetsTableOrderingComposer
    extends Composer<_$AppDatabase, $MediaAssetsTable> {
  $$MediaAssetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get managedLocator => $composableBuilder(
    column: $table.managedLocator,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originalName => $composableBuilder(
    column: $table.originalName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extension => $composableBuilder(
    column: $table.extension,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get byteSize => $composableBuilder(
    column: $table.byteSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get originalModifiedAt => $composableBuilder(
    column: $table.originalModifiedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get knownDurationMillis => $composableBuilder(
    column: $table.knownDurationMillis,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cleanupState => $composableBuilder(
    column: $table.cleanupState,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MediaAssetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MediaAssetsTable> {
  $$MediaAssetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get managedLocator => $composableBuilder(
    column: $table.managedLocator,
    builder: (column) => column,
  );

  GeneratedColumn<String> get originalName => $composableBuilder(
    column: $table.originalName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get extension =>
      $composableBuilder(column: $table.extension, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get byteSize =>
      $composableBuilder(column: $table.byteSize, builder: (column) => column);

  GeneratedColumn<DateTime> get originalModifiedAt => $composableBuilder(
    column: $table.originalModifiedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get knownDurationMillis => $composableBuilder(
    column: $table.knownDurationMillis,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cleanupState => $composableBuilder(
    column: $table.cleanupState,
    builder: (column) => column,
  );

  Expression<T> projectTracksRefs<T extends Object>(
    Expression<T> Function($$ProjectTracksTableAnnotationComposer a) f,
  ) {
    final $$ProjectTracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.projectTracks,
      getReferencedColumn: (t) => t.mediaAssetId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectTracksTableAnnotationComposer(
            $db: $db,
            $table: $db.projectTracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MediaAssetsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MediaAssetsTable,
          MediaAsset,
          $$MediaAssetsTableFilterComposer,
          $$MediaAssetsTableOrderingComposer,
          $$MediaAssetsTableAnnotationComposer,
          $$MediaAssetsTableCreateCompanionBuilder,
          $$MediaAssetsTableUpdateCompanionBuilder,
          (MediaAsset, $$MediaAssetsTableReferences),
          MediaAsset,
          PrefetchHooks Function({bool projectTracksRefs})
        > {
  $$MediaAssetsTableTableManager(_$AppDatabase db, $MediaAssetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MediaAssetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MediaAssetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MediaAssetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> managedLocator = const Value.absent(),
                Value<String> originalName = const Value.absent(),
                Value<String> extension = const Value.absent(),
                Value<String?> mimeType = const Value.absent(),
                Value<int> byteSize = const Value.absent(),
                Value<DateTime?> originalModifiedAt = const Value.absent(),
                Value<DateTime> importedAt = const Value.absent(),
                Value<int?> knownDurationMillis = const Value.absent(),
                Value<String> cleanupState = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MediaAssetsCompanion(
                id: id,
                managedLocator: managedLocator,
                originalName: originalName,
                extension: extension,
                mimeType: mimeType,
                byteSize: byteSize,
                originalModifiedAt: originalModifiedAt,
                importedAt: importedAt,
                knownDurationMillis: knownDurationMillis,
                cleanupState: cleanupState,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String managedLocator,
                required String originalName,
                required String extension,
                Value<String?> mimeType = const Value.absent(),
                required int byteSize,
                Value<DateTime?> originalModifiedAt = const Value.absent(),
                required DateTime importedAt,
                Value<int?> knownDurationMillis = const Value.absent(),
                Value<String> cleanupState = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MediaAssetsCompanion.insert(
                id: id,
                managedLocator: managedLocator,
                originalName: originalName,
                extension: extension,
                mimeType: mimeType,
                byteSize: byteSize,
                originalModifiedAt: originalModifiedAt,
                importedAt: importedAt,
                knownDurationMillis: knownDurationMillis,
                cleanupState: cleanupState,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$MediaAssetsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({projectTracksRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (projectTracksRefs) db.projectTracks,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (projectTracksRefs)
                    await $_getPrefetchedData<
                      MediaAsset,
                      $MediaAssetsTable,
                      ProjectTrack
                    >(
                      currentTable: table,
                      referencedTable: $$MediaAssetsTableReferences
                          ._projectTracksRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$MediaAssetsTableReferences(
                            db,
                            table,
                            p0,
                          ).projectTracksRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where(
                            (e) => e.mediaAssetId == item.id,
                          ),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$MediaAssetsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MediaAssetsTable,
      MediaAsset,
      $$MediaAssetsTableFilterComposer,
      $$MediaAssetsTableOrderingComposer,
      $$MediaAssetsTableAnnotationComposer,
      $$MediaAssetsTableCreateCompanionBuilder,
      $$MediaAssetsTableUpdateCompanionBuilder,
      (MediaAsset, $$MediaAssetsTableReferences),
      MediaAsset,
      PrefetchHooks Function({bool projectTracksRefs})
    >;
typedef $$ProjectTracksTableCreateCompanionBuilder =
    ProjectTracksCompanion Function({
      required String id,
      required String projectId,
      required String mediaAssetId,
      required String title,
      required int trackOrder,
      Value<double> trackVolume,
      Value<bool> muted,
      Value<int> savedPositionMillis,
      Value<bool> completed,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$ProjectTracksTableUpdateCompanionBuilder =
    ProjectTracksCompanion Function({
      Value<String> id,
      Value<String> projectId,
      Value<String> mediaAssetId,
      Value<String> title,
      Value<int> trackOrder,
      Value<double> trackVolume,
      Value<bool> muted,
      Value<int> savedPositionMillis,
      Value<bool> completed,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

final class $$ProjectTracksTableReferences
    extends BaseReferences<_$AppDatabase, $ProjectTracksTable, ProjectTrack> {
  $$ProjectTracksTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ProjectsTable _projectIdTable(_$AppDatabase db) =>
      db.projects.createAlias(
        $_aliasNameGenerator(db.projectTracks.projectId, db.projects.id),
      );

  $$ProjectsTableProcessedTableManager get projectId {
    final $_column = $_itemColumn<String>('project_id')!;

    final manager = $$ProjectsTableTableManager(
      $_db,
      $_db.projects,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_projectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $MediaAssetsTable _mediaAssetIdTable(_$AppDatabase db) =>
      db.mediaAssets.createAlias(
        $_aliasNameGenerator(db.projectTracks.mediaAssetId, db.mediaAssets.id),
      );

  $$MediaAssetsTableProcessedTableManager get mediaAssetId {
    final $_column = $_itemColumn<String>('media_asset_id')!;

    final manager = $$MediaAssetsTableTableManager(
      $_db,
      $_db.mediaAssets,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_mediaAssetIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ProjectTracksTableFilterComposer
    extends Composer<_$AppDatabase, $ProjectTracksTable> {
  $$ProjectTracksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trackOrder => $composableBuilder(
    column: $table.trackOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get trackVolume => $composableBuilder(
    column: $table.trackVolume,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get muted => $composableBuilder(
    column: $table.muted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get savedPositionMillis => $composableBuilder(
    column: $table.savedPositionMillis,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ProjectsTableFilterComposer get projectId {
    final $$ProjectsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableFilterComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$MediaAssetsTableFilterComposer get mediaAssetId {
    final $$MediaAssetsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.mediaAssetId,
      referencedTable: $db.mediaAssets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MediaAssetsTableFilterComposer(
            $db: $db,
            $table: $db.mediaAssets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ProjectTracksTableOrderingComposer
    extends Composer<_$AppDatabase, $ProjectTracksTable> {
  $$ProjectTracksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trackOrder => $composableBuilder(
    column: $table.trackOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get trackVolume => $composableBuilder(
    column: $table.trackVolume,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get muted => $composableBuilder(
    column: $table.muted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get savedPositionMillis => $composableBuilder(
    column: $table.savedPositionMillis,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProjectsTableOrderingComposer get projectId {
    final $$ProjectsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableOrderingComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$MediaAssetsTableOrderingComposer get mediaAssetId {
    final $$MediaAssetsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.mediaAssetId,
      referencedTable: $db.mediaAssets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MediaAssetsTableOrderingComposer(
            $db: $db,
            $table: $db.mediaAssets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ProjectTracksTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProjectTracksTable> {
  $$ProjectTracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get trackOrder => $composableBuilder(
    column: $table.trackOrder,
    builder: (column) => column,
  );

  GeneratedColumn<double> get trackVolume => $composableBuilder(
    column: $table.trackVolume,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get muted =>
      $composableBuilder(column: $table.muted, builder: (column) => column);

  GeneratedColumn<int> get savedPositionMillis => $composableBuilder(
    column: $table.savedPositionMillis,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$ProjectsTableAnnotationComposer get projectId {
    final $$ProjectsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableAnnotationComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$MediaAssetsTableAnnotationComposer get mediaAssetId {
    final $$MediaAssetsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.mediaAssetId,
      referencedTable: $db.mediaAssets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MediaAssetsTableAnnotationComposer(
            $db: $db,
            $table: $db.mediaAssets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ProjectTracksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProjectTracksTable,
          ProjectTrack,
          $$ProjectTracksTableFilterComposer,
          $$ProjectTracksTableOrderingComposer,
          $$ProjectTracksTableAnnotationComposer,
          $$ProjectTracksTableCreateCompanionBuilder,
          $$ProjectTracksTableUpdateCompanionBuilder,
          (ProjectTrack, $$ProjectTracksTableReferences),
          ProjectTrack,
          PrefetchHooks Function({bool projectId, bool mediaAssetId})
        > {
  $$ProjectTracksTableTableManager(_$AppDatabase db, $ProjectTracksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProjectTracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProjectTracksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProjectTracksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> projectId = const Value.absent(),
                Value<String> mediaAssetId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<int> trackOrder = const Value.absent(),
                Value<double> trackVolume = const Value.absent(),
                Value<bool> muted = const Value.absent(),
                Value<int> savedPositionMillis = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProjectTracksCompanion(
                id: id,
                projectId: projectId,
                mediaAssetId: mediaAssetId,
                title: title,
                trackOrder: trackOrder,
                trackVolume: trackVolume,
                muted: muted,
                savedPositionMillis: savedPositionMillis,
                completed: completed,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String projectId,
                required String mediaAssetId,
                required String title,
                required int trackOrder,
                Value<double> trackVolume = const Value.absent(),
                Value<bool> muted = const Value.absent(),
                Value<int> savedPositionMillis = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ProjectTracksCompanion.insert(
                id: id,
                projectId: projectId,
                mediaAssetId: mediaAssetId,
                title: title,
                trackOrder: trackOrder,
                trackVolume: trackVolume,
                muted: muted,
                savedPositionMillis: savedPositionMillis,
                completed: completed,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ProjectTracksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({projectId = false, mediaAssetId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (projectId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.projectId,
                                referencedTable: $$ProjectTracksTableReferences
                                    ._projectIdTable(db),
                                referencedColumn: $$ProjectTracksTableReferences
                                    ._projectIdTable(db)
                                    .id,
                              )
                              as T;
                    }
                    if (mediaAssetId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.mediaAssetId,
                                referencedTable: $$ProjectTracksTableReferences
                                    ._mediaAssetIdTable(db),
                                referencedColumn: $$ProjectTracksTableReferences
                                    ._mediaAssetIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ProjectTracksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProjectTracksTable,
      ProjectTrack,
      $$ProjectTracksTableFilterComposer,
      $$ProjectTracksTableOrderingComposer,
      $$ProjectTracksTableAnnotationComposer,
      $$ProjectTracksTableCreateCompanionBuilder,
      $$ProjectTracksTableUpdateCompanionBuilder,
      (ProjectTrack, $$ProjectTracksTableReferences),
      ProjectTrack,
      PrefetchHooks Function({bool projectId, bool mediaAssetId})
    >;
typedef $$SchemaMetadataTableCreateCompanionBuilder =
    SchemaMetadataCompanion Function({
      Value<int> schemaVersion,
      required String applicationVersion,
      required DateTime migratedAt,
    });
typedef $$SchemaMetadataTableUpdateCompanionBuilder =
    SchemaMetadataCompanion Function({
      Value<int> schemaVersion,
      Value<String> applicationVersion,
      Value<DateTime> migratedAt,
    });

class $$SchemaMetadataTableFilterComposer
    extends Composer<_$AppDatabase, $SchemaMetadataTable> {
  $$SchemaMetadataTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get applicationVersion => $composableBuilder(
    column: $table.applicationVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get migratedAt => $composableBuilder(
    column: $table.migratedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SchemaMetadataTableOrderingComposer
    extends Composer<_$AppDatabase, $SchemaMetadataTable> {
  $$SchemaMetadataTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get applicationVersion => $composableBuilder(
    column: $table.applicationVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get migratedAt => $composableBuilder(
    column: $table.migratedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SchemaMetadataTableAnnotationComposer
    extends Composer<_$AppDatabase, $SchemaMetadataTable> {
  $$SchemaMetadataTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get applicationVersion => $composableBuilder(
    column: $table.applicationVersion,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get migratedAt => $composableBuilder(
    column: $table.migratedAt,
    builder: (column) => column,
  );
}

class $$SchemaMetadataTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SchemaMetadataTable,
          SchemaMetadataData,
          $$SchemaMetadataTableFilterComposer,
          $$SchemaMetadataTableOrderingComposer,
          $$SchemaMetadataTableAnnotationComposer,
          $$SchemaMetadataTableCreateCompanionBuilder,
          $$SchemaMetadataTableUpdateCompanionBuilder,
          (
            SchemaMetadataData,
            BaseReferences<
              _$AppDatabase,
              $SchemaMetadataTable,
              SchemaMetadataData
            >,
          ),
          SchemaMetadataData,
          PrefetchHooks Function()
        > {
  $$SchemaMetadataTableTableManager(
    _$AppDatabase db,
    $SchemaMetadataTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SchemaMetadataTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SchemaMetadataTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SchemaMetadataTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> schemaVersion = const Value.absent(),
                Value<String> applicationVersion = const Value.absent(),
                Value<DateTime> migratedAt = const Value.absent(),
              }) => SchemaMetadataCompanion(
                schemaVersion: schemaVersion,
                applicationVersion: applicationVersion,
                migratedAt: migratedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> schemaVersion = const Value.absent(),
                required String applicationVersion,
                required DateTime migratedAt,
              }) => SchemaMetadataCompanion.insert(
                schemaVersion: schemaVersion,
                applicationVersion: applicationVersion,
                migratedAt: migratedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SchemaMetadataTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SchemaMetadataTable,
      SchemaMetadataData,
      $$SchemaMetadataTableFilterComposer,
      $$SchemaMetadataTableOrderingComposer,
      $$SchemaMetadataTableAnnotationComposer,
      $$SchemaMetadataTableCreateCompanionBuilder,
      $$SchemaMetadataTableUpdateCompanionBuilder,
      (
        SchemaMetadataData,
        BaseReferences<_$AppDatabase, $SchemaMetadataTable, SchemaMetadataData>,
      ),
      SchemaMetadataData,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ProjectsTableTableManager get projects =>
      $$ProjectsTableTableManager(_db, _db.projects);
  $$MediaAssetsTableTableManager get mediaAssets =>
      $$MediaAssetsTableTableManager(_db, _db.mediaAssets);
  $$ProjectTracksTableTableManager get projectTracks =>
      $$ProjectTracksTableTableManager(_db, _db.projectTracks);
  $$SchemaMetadataTableTableManager get schemaMetadata =>
      $$SchemaMetadataTableTableManager(_db, _db.schemaMetadata);
}
