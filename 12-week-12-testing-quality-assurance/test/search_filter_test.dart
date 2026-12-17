// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week_12_testing_quality_assurance/features/announcements/domain/entities/announcement.dart';
import 'package:week_12_testing_quality_assurance/features/announcements/domain/repositories/announcement_repository.dart';
import 'package:week_12_testing_quality_assurance/features/announcements/domain/usecases/search_announcements_use_case.dart';
import 'package:week_12_testing_quality_assurance/features/announcements/presentation/providers/announcement_providers.dart';
import 'package:week_12_testing_quality_assurance/messaging/push_providers.dart';
import 'package:week_12_testing_quality_assurance/pages/home_page.dart';

class _FakeAnnouncementRepository implements AnnouncementRepository {
  static const _items = [
    Announcement(
      id: '1',
      title: 'Batas Akhir Pengisian KRS Semester Ganjil',
      category: 'Akademik',
      date: '08 Oktober 2026',
      body: 'Batas akhir pengisian KRS.',
    ),
    Announcement(
      id: '2',
      title: 'Pendaftaran Webinar Cloud & Flutter Mobile',
      category: 'Kemahasiswaan',
      date: '07 Oktober 2026',
      body: 'Webinar industri cloud dan mobile.',
    ),
    Announcement(
      id: '3',
      title: 'Perubahan Ruang Kuliah Pemrograman Mobile',
      category: 'Jadwal Kuliah',
      date: 'Hari ini, 12:45 WIB',
      body: 'Kuliah dipindahkan ke Lab JTI.',
    ),
  ];

  @override
  Future<List<Announcement>> getAll() async => _items;

  @override
  Future<List<Announcement>> fetchPage({
    required int page,
    int pageSize = 10,
  }) async {
    final start = (page - 1) * pageSize;
    if (start >= _items.length) return const [];
    final end = (start + pageSize).clamp(0, _items.length);
    return _items.sublist(start, end);
  }

  @override
  Future<Announcement> getById(String id) async =>
      _items.firstWhere((e) => e.id == id, orElse: () => _items.first);
}

void main() {
  const sampleItems = _FakeAnnouncementRepository._items;
  const searchUseCase = SearchAnnouncementsUseCase();

  group('SearchAnnouncementsUseCase', () {
    test('query kosong atau spasi saja mengembalikan semua pengumuman', () {
      expect(searchUseCase(sampleItems, ''), hasLength(3));
      expect(searchUseCase(sampleItems, '   '), hasLength(3));
    });

    test('filter abaikan huruf besar/kecil dan spasi di tepi', () {
      final result = searchUseCase(sampleItems, '  mobile  ');
      expect(result, hasLength(2));
      expect(result.map((e) => e.id), containsAll(['2', '3']));
    });

    test('query tak cocok mengembalikan list kosong', () {
      expect(searchUseCase(sampleItems, 'zzz-tak-ada'), isEmpty);
    });
  });

  group('HomePage search widget', () {
    Widget buildTestableHome() {
      return ProviderScope(
        overrides: [
          announcementRepositoryProvider.overrideWithValue(
            _FakeAnnouncementRepository(),
          ),
          fcmTokenInitializerProvider.overrideWithValue(
            ({required onToken}) async => onToken('fake-fcm-token-123456'),
          ),
        ],
        child: const MaterialApp(home: HomePage()),
      );
    }

    testWidgets(
      'menampilkan semua item, filter hasil, dan empty state + reset',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(buildTestableHome());
        await tester.pumpAndSettle();

        expect(
          find.text('Batas Akhir Pengisian KRS Semester Ganjil'),
          findsOneWidget,
        );
        expect(
          find.text('Pendaftaran Webinar Cloud & Flutter Mobile'),
          findsOneWidget,
        );
        expect(
          find.text('Perubahan Ruang Kuliah Pemrograman Mobile'),
          findsOneWidget,
        );

        // Query cocok (case-insensitive)
        await tester.enterText(
          find.byKey(const Key('search_announcement_field')),
          'krs',
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Batas Akhir Pengisian KRS Semester Ganjil'),
          findsOneWidget,
        );
        expect(
          find.text('Pendaftaran Webinar Cloud & Flutter Mobile'),
          findsNothing,
        );

        // Query tak cocok -> empty state muncul
        await tester.enterText(
          find.byKey(const Key('search_announcement_field')),
          'zzz-tak-ada',
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('empty_search_state')), findsOneWidget);
        expect(find.text('Pengumuman tidak ditemukan'), findsOneWidget);

        // Tekan Reset Pencarian -> semua item kembali tampil
        await tester.tap(find.byKey(const Key('reset_search_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('empty_search_state')), findsNothing);
        expect(
          find.text('Batas Akhir Pengisian KRS Semester Ganjil'),
          findsOneWidget,
        );
        expect(
          find.text('Perubahan Ruang Kuliah Pemrograman Mobile'),
          findsOneWidget,
        );
      },
    );
  });
}
