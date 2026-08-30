class AlbumModel {
  final String id;
  final String name;
  final String? coverPhotoId;
  final bool isLocked;
  final int photoCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AlbumModel({
    required this.id,
    required this.name,
    this.coverPhotoId,
    this.isLocked = false,
    this.photoCount = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  AlbumModel copyWith({
    String? id,
    String? name,
    String? coverPhotoId,
    bool? isLocked,
    int? photoCount,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AlbumModel(
      id: id ?? this.id,
      name: name ?? this.name,
      coverPhotoId: coverPhotoId ?? this.coverPhotoId,
      isLocked: isLocked ?? this.isLocked,
      photoCount: photoCount ?? this.photoCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'coverPhotoId': coverPhotoId,
      'isLocked': isLocked ? 1 : 0,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory AlbumModel.fromMap(Map<String, dynamic> map) {
    return AlbumModel(
      id: map['id'] as String,
      name: map['name'] as String,
      coverPhotoId: map['coverPhotoId'] as String?,
      isLocked: (map['isLocked'] as int) == 1,
      photoCount: (map['photoCount'] as int?) ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] as int),
    );
  }
}
