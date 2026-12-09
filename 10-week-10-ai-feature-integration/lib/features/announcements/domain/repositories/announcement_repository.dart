import '../entities/announcement.dart';

/// Kontrak repository pengumuman — berada di domain layer.
abstract interface class AnnouncementRepository {
  Future<List<Announcement>> getAll();
  Future<Announcement> getById(String id);
}
