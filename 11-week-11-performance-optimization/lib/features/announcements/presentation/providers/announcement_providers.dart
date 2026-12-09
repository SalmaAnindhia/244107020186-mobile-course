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

class PaginatedAnnouncementsState {
  const PaginatedAnnouncementsState({
    this.items = const [],
    this.page = 1,
    this.pageSize = 10,
    this.isInitialLoading = true,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
  });

  final List<Announcement> items;
  final int page;
  final int pageSize;
  final bool isInitialLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final Object? error;

  PaginatedAnnouncementsState copyWith({
    List<Announcement>? items,
    int? page,
    bool? isInitialLoading,
    bool? isLoadingMore,
    bool? hasMore,
    Object? error,
    bool clearError = false,
  }) {
    return PaginatedAnnouncementsState(
      items: items ?? this.items,
      page: page ?? this.page,
      pageSize: pageSize,
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class PaginatedAnnouncementsNotifier
    extends Notifier<PaginatedAnnouncementsState> {
  @override
  PaginatedAnnouncementsState build() {
    Future.microtask(loadInitial);
    return const PaginatedAnnouncementsState();
  }

  Future<void> loadInitial() async {
    state = state.copyWith(isInitialLoading: true, clearError: true);
    try {
      final firstPage = await ref
          .read(announcementRepositoryProvider)
          .fetchPage(page: 1, pageSize: state.pageSize);
      if (!ref.mounted) return;
      state = state.copyWith(
        items: firstPage,
        page: 2,
        isInitialLoading: false,
        hasMore: firstPage.length >= state.pageSize,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(isInitialLoading: false, error: e);
    }
  }

  Future<void> loadNextPage() async {
    if (state.isInitialLoading || state.isLoadingMore || !state.hasMore) return;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    try {
      final next = await ref
          .read(announcementRepositoryProvider)
          .fetchPage(page: state.page, pageSize: state.pageSize);
      if (!ref.mounted) return;
      state = state.copyWith(
        items: [...state.items, ...next],
        page: state.page + 1,
        isLoadingMore: false,
        hasMore: next.length >= state.pageSize,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(isLoadingMore: false, error: e);
    }
  }
}

final paginatedAnnouncementsProvider =
    NotifierProvider<
      PaginatedAnnouncementsNotifier,
      PaginatedAnnouncementsState
    >(PaginatedAnnouncementsNotifier.new);
