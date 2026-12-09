import '../entities/announcement.dart';

/// Use case murni untuk memfilter daftar pengumuman berdasarkan query.
/// Aturan bisnis: trim spasi dan pencocokan case-insensitive pada judul/kategori.
class SearchAnnouncementsUseCase {
  const SearchAnnouncementsUseCase();

  List<Announcement> call(List<Announcement> items, String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return List<Announcement>.unmodifiable(items);

    return items
        .where(
          (item) =>
              item.title.toLowerCase().contains(normalized) ||
              item.category.toLowerCase().contains(normalized),
        )
        .toList(growable: false);
  }
}
