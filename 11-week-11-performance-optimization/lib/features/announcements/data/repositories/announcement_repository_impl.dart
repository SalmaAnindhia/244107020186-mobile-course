import '../../domain/entities/announcement.dart';
import '../../domain/repositories/announcement_repository.dart';

/// Cache lokal in-memory untuk strategi Stale-While-Revalidate.
class InMemoryAnnouncementCache {
  InMemoryAnnouncementCache({this.ttl = const Duration(minutes: 5)});

  final Duration ttl;
  List<Announcement>? _items;
  DateTime? _updatedAt;

  int hitCount = 0;
  int missCount = 0;

  List<Announcement>? get validItems {
    final items = _items;
    final updated = _updatedAt;
    if (items == null || updated == null) {
      missCount++;
      return null;
    }
    if (DateTime.now().difference(updated) > ttl) {
      missCount++;
      return items; // kembalikan stale untuk direvalidasi di latar belakang
    }
    hitCount++;
    return items;
  }

  bool get isFresh {
    final updated = _updatedAt;
    return _items != null &&
        updated != null &&
        DateTime.now().difference(updated) <= ttl;
  }

  void put(List<Announcement> items) {
    _items = List<Announcement>.unmodifiable(items);
    _updatedAt = DateTime.now();
  }

  void clear() {
    _items = null;
    _updatedAt = null;
  }
}

/// Implementasi repository pengumuman dengan cache Stale-While-Revalidate
/// dan dukungan pagination untuk lazy loading.
class AnnouncementRepositoryImpl implements AnnouncementRepository {
  AnnouncementRepositoryImpl({
    InMemoryAnnouncementCache? cache,
    this.simulatedDelay = Duration.zero,
  }) : _cache = cache ?? InMemoryAnnouncementCache();

  final InMemoryAnnouncementCache _cache;
  final Duration simulatedDelay;

  int remoteFetchCount = 0;
  int get cacheHitCount => _cache.hitCount;

  @override
  Future<List<Announcement>> getAll({
    void Function(List<Announcement> fresh)? onRevalidated,
  }) async {
    final cached = _cache.validItems;
    if (cached != null && _cache.isFresh) {
      return cached;
    }

    if (cached != null) {
      // Stale-While-Revalidate: kembalikan data lama segera, refresh di background
      _refreshFromSource().then((fresh) {
        onRevalidated?.call(fresh);
      });
      return cached;
    }

    return _refreshFromSource();
  }

  Future<List<Announcement>> _refreshFromSource() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
    remoteFetchCount++;
    final fresh = _database.values.toList(growable: false);
    _cache.put(fresh);
    return fresh;
  }

  @override
  Future<List<Announcement>> fetchPage({
    required int page,
    int pageSize = 10,
  }) async {
    if (page < 1 || pageSize < 1) return const [];
    final all = await getAll();
    final start = (page - 1) * pageSize;
    if (start >= all.length) return const [];
    final end = (start + pageSize).clamp(0, all.length);
    return all.sublist(start, end);
  }

  @override
  Future<Announcement> getById(String id) async {
    return _database[id] ??
        Announcement(
          id: id,
          title: 'Detail Pengumuman #$id',
          category: 'Umum',
          date: 'Hari ini',
          body:
              'Ini adalah konten rincian untuk pengumuman ID: $id. Notifikasi deep linking berhasil mengarahkan pengguna ke halaman rute spesifik.',
        );
  }

  static final Map<String, Announcement> _database = {
    '1': const Announcement(
      id: '1',
      title: 'Batas Akhir Pengisian KRS Semester Ganjil',
      category: 'Akademik',
      date: '08 Oktober 2026',
      body: 'Diberitahukan kepada seluruh mahasiswa JTI Polinema bahwa batas akhir pengisian dan persetujuan KRS oleh Dosen Pembina Akademik adalah Jumat, 10 Oktober 2026 pukul 23.59 WIB.',
    ),
    '2': const Announcement(
      id: '2',
      title: 'Pendaftaran Webinar Cloud & Flutter Mobile',
      category: 'Kemahasiswaan',
      date: '07 Oktober 2026',
      body: 'Ikuti webinar industri terkini seputar arsitektur cloud dan pengembangan mobile cross-platform bersama Google Developer Experts. Terbuka gratis dengan sertifikat.',
    ),
    '3': const Announcement(
      id: '3',
      title: 'Perubahan Ruang Kuliah Pemrograman Mobile',
      category: 'Jadwal Kuliah',
      date: 'Hari ini, 12:45 WIB',
      body: 'Pemberitahuan perubahan ruangan: Perkuliahan Pemrograman Mobile kelas TI-2B siang ini dipindahkan dari Gedung Sipil ke Lab JTI Gedung Presisi Lt. 6 Ruang A2 pukul 13.00 WIB.',
    ),
    for (var i = 4; i <= 24; i++)
      '$i': Announcement(
        id: '$i',
        title: 'Informasi Akademik & Kegiatan Kampus #$i',
        category: i.isEven ? 'Akademik' : 'Kemahasiswaan',
        date: '${(i % 28) + 1} Oktober 2026',
        body:
            'Ringkasan pengumuman kampus ke-$i untuk mendukung pengujian lazy loading dan pagination pada daftar pengumuman.',
      ),
  };
}
