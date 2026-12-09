import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/announcement_repository_impl.dart';
import '../../domain/entities/announcement.dart';
import '../../domain/repositories/announcement_repository.dart';
import '../../domain/usecases/get_announcement_use_case.dart';
import '../../domain/usecases/search_announcements_use_case.dart';

final announcementRepositoryProvider = Provider<AnnouncementRepository>(
  (_) => AnnouncementRepositoryImpl(),
);

final getAnnouncementUseCaseProvider = Provider<GetAnnouncementUseCase>(
  (ref) => GetAnnouncementUseCase(ref.watch(announcementRepositoryProvider)),
);

final searchAnnouncementsUseCaseProvider = Provider<SearchAnnouncementsUseCase>(
  (_) => const SearchAnnouncementsUseCase(),
);

final announcementsListProvider = FutureProvider<List<Announcement>>(
  (ref) => ref.watch(announcementRepositoryProvider).getAll(),
);

final announcementByIdProvider = FutureProvider.family<Announcement, String>((
  ref,
  id,
) {
  return ref.watch(getAnnouncementUseCaseProvider)(id);
});

class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void update(String query) => state = query;

  void clear() => state = '';
}

final searchQueryProvider = NotifierProvider<SearchQueryNotifier, String>(
  SearchQueryNotifier.new,
);

final filteredAnnouncementsProvider = Provider<AsyncValue<List<Announcement>>>((
  ref,
) {
  final listAsync = ref.watch(announcementsListProvider);
  final query = ref.watch(searchQueryProvider);
  final searchUseCase = ref.watch(searchAnnouncementsUseCaseProvider);
  return listAsync.whenData((items) => searchUseCase(items, query));
});
