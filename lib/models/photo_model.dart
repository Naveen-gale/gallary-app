class PhotoModel {
  final String id;
  final String filename;
  final String originalFilename;
  final String storagePath;
  final String? thumbnailPath;
  final String fileType;
  final int fileSize;
  final int? width;
  final int? height;
  final DateTime dateAdded;
  final DateTime? dateTaken;
  final bool isFavorite;
  final bool isLocked;
  final bool isEncrypted;
  final PhotoState state;
  final DateTime? trashedAt;
  final Map<String, dynamic>? metadata;

  const PhotoModel({
    required this.id,
    required this.filename,
    required this.originalFilename,
    required this.storagePath,
    this.thumbnailPath,
    required this.fileType,
    required this.fileSize,
    this.width,
    this.height,
    required this.dateAdded,
    this.dateTaken,
    this.isFavorite = false,
    this.isLocked = false,
    this.isEncrypted = false,
    this.state = PhotoState.normal,
    this.trashedAt,
    this.metadata,
  });

  PhotoModel copyWith({
    String? id,
    String? filename,
    String? originalFilename,
    String? storagePath,
    String? thumbnailPath,
    String? fileType,
    int? fileSize,
    int? width,
    int? height,
    DateTime? dateAdded,
    DateTime? dateTaken,
    bool? isFavorite,
    bool? isLocked,
    bool? isEncrypted,
    PhotoState? state,
    DateTime? trashedAt,
    Map<String, dynamic>? metadata,
  }) {
    return PhotoModel(
      id: id ?? this.id,
      filename: filename ?? this.filename,
      originalFilename: originalFilename ?? this.originalFilename,
      storagePath: storagePath ?? this.storagePath,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      fileType: fileType ?? this.fileType,
      fileSize: fileSize ?? this.fileSize,
      width: width ?? this.width,
      height: height ?? this.height,
      dateAdded: dateAdded ?? this.dateAdded,
      dateTaken: dateTaken ?? this.dateTaken,
      isFavorite: isFavorite ?? this.isFavorite,
      isLocked: isLocked ?? this.isLocked,
      isEncrypted: isEncrypted ?? this.isEncrypted,
      state: state ?? this.state,
      trashedAt: trashedAt ?? this.trashedAt,
      metadata: metadata ?? this.metadata,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'filename': filename,
      'originalFilename': originalFilename,
      'storagePath': storagePath,
      'thumbnailPath': thumbnailPath,
      'fileType': fileType,
      'fileSize': fileSize,
      'width': width,
      'height': height,
      'dateAdded': dateAdded.millisecondsSinceEpoch,
      'dateTaken': dateTaken?.millisecondsSinceEpoch,
      'isFavorite': isFavorite ? 1 : 0,
      'isLocked': isLocked ? 1 : 0,
      'isEncrypted': isEncrypted ? 1 : 0,
      'state': state.name,
      'trashedAt': trashedAt?.millisecondsSinceEpoch,
    };
  }

  factory PhotoModel.fromMap(Map<String, dynamic> map) {
    return PhotoModel(
      id: map['id'] as String,
      filename: map['filename'] as String,
      originalFilename: map['originalFilename'] as String,
      storagePath: map['storagePath'] as String,
      thumbnailPath: map['thumbnailPath'] as String?,
      fileType: map['fileType'] as String,
      fileSize: map['fileSize'] as int,
      width: map['width'] as int?,
      height: map['height'] as int?,
      dateAdded: DateTime.fromMillisecondsSinceEpoch(map['dateAdded'] as int),
      dateTaken: map['dateTaken'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['dateTaken'] as int)
          : null,
      isFavorite: (map['isFavorite'] as int) == 1,
      isLocked: (map['isLocked'] as int) == 1,
      isEncrypted: (map['isEncrypted'] as int) == 1,
      state: PhotoState.values.firstWhere(
        (e) => e.name == map['state'],
        orElse: () => PhotoState.normal,
      ),
      trashedAt: map['trashedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['trashedAt'] as int)
          : null,
    );
  }

  String get displayDate {
    final d = dateTaken ?? dateAdded;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final photoDay = DateTime(d.year, d.month, d.day);
    final diff = today.difference(photoDay).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff < 7) return '$diff days ago';
    return '${d.day}/${d.month}/${d.year}';
  }

  String get fileSizeFormatted {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    if (fileSize < 1024 * 1024 * 1024) {
      return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(fileSize / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}

enum PhotoState {
  normal,
  trash,
}
