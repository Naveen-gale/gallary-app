import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/photo_model.dart';
import '../models/album_model.dart';

class DatabaseService {
  static Database? _database;
  static const String _dbName = 'akshu_gallery.db';
  static const int _dbVersion = 1;

  static Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  static Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);
    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
    );
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE photos (
        id TEXT PRIMARY KEY,
        filename TEXT NOT NULL,
        originalFilename TEXT NOT NULL,
        storagePath TEXT NOT NULL,
        thumbnailPath TEXT,
        fileType TEXT NOT NULL,
        fileSize INTEGER NOT NULL,
        width INTEGER,
        height INTEGER,
        dateAdded INTEGER NOT NULL,
        dateTaken INTEGER,
        isFavorite INTEGER NOT NULL DEFAULT 0,
        isLocked INTEGER NOT NULL DEFAULT 0,
        isEncrypted INTEGER NOT NULL DEFAULT 0,
        state TEXT NOT NULL DEFAULT 'normal',
        trashedAt INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE albums (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        coverPhotoId TEXT,
        isLocked INTEGER NOT NULL DEFAULT 0,
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE photo_albums (
        photoId TEXT NOT NULL,
        albumId TEXT NOT NULL,
        PRIMARY KEY (photoId, albumId),
        FOREIGN KEY (photoId) REFERENCES photos(id) ON DELETE CASCADE,
        FOREIGN KEY (albumId) REFERENCES albums(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('CREATE INDEX idx_photos_state ON photos(state)');
    await db.execute('CREATE INDEX idx_photos_favorite ON photos(isFavorite)');
    await db.execute('CREATE INDEX idx_photos_locked ON photos(isLocked)');
    await db.execute('CREATE INDEX idx_photos_date ON photos(dateAdded)');
    await db.execute('CREATE INDEX idx_photo_albums_album ON photo_albums(albumId)');
  }

  // ── Photos ──

  static Future<int> insertPhoto(PhotoModel photo) async {
    final db = await database;
    return await db.insert('photos', photo.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<int> updatePhoto(PhotoModel photo) async {
    final db = await database;
    return await db.update(
      'photos',
      photo.toMap(),
      where: 'id = ?',
      whereArgs: [photo.id],
    );
  }

  static Future<int> deletePhoto(String id) async {
    final db = await database;
    return await db.delete('photos', where: 'id = ?', whereArgs: [id]);
  }

  static Future<PhotoModel?> getPhoto(String id) async {
    final db = await database;
    final maps = await db.query('photos', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return PhotoModel.fromMap(maps.first);
  }

  static Future<List<PhotoModel>> getAllPhotos({
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    final db = await database;
    final maps = await db.query(
      'photos',
      where: 'state = ?',
      whereArgs: ['normal'],
      orderBy: orderBy ?? 'dateAdded DESC',
      limit: limit,
      offset: offset,
    );
    return maps.map((m) => PhotoModel.fromMap(m)).toList();
  }

  static Future<List<PhotoModel>> getFavoritePhotos() async {
    final db = await database;
    final maps = await db.query(
      'photos',
      where: 'isFavorite = 1 AND state = ?',
      whereArgs: ['normal'],
      orderBy: 'dateAdded DESC',
    );
    return maps.map((m) => PhotoModel.fromMap(m)).toList();
  }

  static Future<List<PhotoModel>> getLockedPhotos() async {
    final db = await database;
    final maps = await db.query(
      'photos',
      where: 'isLocked = 1 AND state = ?',
      whereArgs: ['normal'],
      orderBy: 'dateAdded DESC',
    );
    return maps.map((m) => PhotoModel.fromMap(m)).toList();
  }

  static Future<List<PhotoModel>> getTrashedPhotos() async {
    final db = await database;
    final maps = await db.query(
      'photos',
      where: 'state = ?',
      whereArgs: ['trash'],
      orderBy: 'trashedAt DESC',
    );
    return maps.map((m) => PhotoModel.fromMap(m)).toList();
  }

  static Future<List<PhotoModel>> searchPhotos(String query) async {
    final db = await database;
    final maps = await db.query(
      'photos',
      where: '(filename LIKE ? OR originalFilename LIKE ?) AND state = ? AND isLocked = 0',
      whereArgs: ['%$query%', '%$query%', 'normal'],
      orderBy: 'dateAdded DESC',
    );
    return maps.map((m) => PhotoModel.fromMap(m)).toList();
  }

  static Future<int> getPhotoCount() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM photos WHERE state = ?',
      ['normal'],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  static Future<int> getTrashCount() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM photos WHERE state = ?',
      ['trash'],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ── Albums ──

  static Future<int> insertAlbum(AlbumModel album) async {
    final db = await database;
    return await db.insert('albums', album.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<int> updateAlbum(AlbumModel album) async {
    final db = await database;
    return await db.update(
      'albums',
      album.toMap(),
      where: 'id = ?',
      whereArgs: [album.id],
    );
  }

  static Future<int> deleteAlbum(String id) async {
    final db = await database;
    await db.delete('photo_albums', where: 'albumId = ?', whereArgs: [id]);
    return await db.delete('albums', where: 'id = ?', whereArgs: [id]);
  }

  static Future<List<AlbumModel>> getAllAlbums() async {
    final db = await database;
    final maps = await db.rawQuery('''
      SELECT a.*, COUNT(pa.photoId) as photoCount 
      FROM albums a 
      LEFT JOIN photo_albums pa ON a.id = pa.albumId 
      GROUP BY a.id 
      ORDER BY a.updatedAt DESC
    ''');
    return maps.map((m) => AlbumModel.fromMap(m)).toList();
  }

  static Future<AlbumModel?> getAlbum(String id) async {
    final db = await database;
    final maps = await db.rawQuery('''
      SELECT a.*, COUNT(pa.photoId) as photoCount 
      FROM albums a 
      LEFT JOIN photo_albums pa ON a.id = pa.albumId 
      WHERE a.id = ? 
      GROUP BY a.id
    ''', [id]);
    if (maps.isEmpty) return null;
    return AlbumModel.fromMap(maps.first);
  }

  // ── Photo-Album relationship ──

  static Future<void> addPhotoToAlbum(String photoId, String albumId) async {
    final db = await database;
    await db.insert(
      'photo_albums',
      {'photoId': photoId, 'albumId': albumId},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    await db.update(
      'albums',
      {'updatedAt': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [albumId],
    );
  }

  static Future<void> removePhotoFromAlbum(String photoId, String albumId) async {
    final db = await database;
    await db.delete(
      'photo_albums',
      where: 'photoId = ? AND albumId = ?',
      whereArgs: [photoId, albumId],
    );
  }

  static Future<List<PhotoModel>> getAlbumPhotos(String albumId) async {
    final db = await database;
    final maps = await db.rawQuery('''
      SELECT p.* FROM photos p 
      INNER JOIN photo_albums pa ON p.id = pa.photoId 
      WHERE pa.albumId = ? AND p.state = 'normal'
      ORDER BY p.dateAdded DESC
    ''', [albumId]);
    return maps.map((m) => PhotoModel.fromMap(m)).toList();
  }

  static Future<List<String>> getAlbumIdsForPhoto(String photoId) async {
    final db = await database;
    final maps = await db.query(
      'photo_albums',
      columns: ['albumId'],
      where: 'photoId = ?',
      whereArgs: [photoId],
    );
    return maps.map((m) => m['albumId'] as String).toList();
  }

  // ── Utility ──

  static Future<int> getTotalStorageUsed() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COALESCE(SUM(fileSize), 0) as total FROM photos',
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  static Future<void> emptyTrash() async {
    final db = await database;
    await db.delete('photos', where: 'state = ?', whereArgs: ['trash']);
  }

  static Future<void> close() async {
    final db = await database;
    await db.close();
    _database = null;
  }
}
