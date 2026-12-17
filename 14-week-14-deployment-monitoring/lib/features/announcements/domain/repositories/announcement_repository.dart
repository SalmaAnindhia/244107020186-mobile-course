import '../entities/announcement.dart';

/// Kontrak repository pengumuman — berada di domain layer.
abstract interface class AnnouncementRepository {
  Future<List<Announcement>> getAll();
  Future<List<Announcement>> fetchPage({required int page, int pageSize = 10});
  Future<Announcement> getById(String id);
}
