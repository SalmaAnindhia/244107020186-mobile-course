// ignore: deprecated_member_use
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/announcements/domain/entities/announcement.dart';
import '../features/announcements/presentation/providers/announcement_providers.dart';
import '../messaging/push_providers.dart';
import '../monitoring/telemetry_service.dart';
import '../providers/auth_provider.dart';
import '../routes.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      if (ref.read(searchQueryProvider).trim().isEmpty) {
        ref.read(paginatedAnnouncementsProvider.notifier).loadNextPage();
      }
    }
  }

  void _resetSearch() {
    _searchController.clear();
    ref.read(searchQueryProvider.notifier).clear();
  }

  void _openAiChat() => context.push(Routes.aiChat);

  void _logout() => ref.read(authStateProvider.notifier).logout();

  Future<void> _sendBetaFeedback() async {
    try {
      await ref
          .read(telemetryServiceProvider)
          .logBetaFeedback(screenName: 'home');
    } catch (_) {
      // Fallback aman bila Firebase belum terinisialisasi di perangkat uji.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          key: Key('beta_feedback_snackbar'),
          content: Text(
            'Beta v1.2.0+3: event beta_feedback_sent tercatat tanpa data sensitif.',
          ),
        ),
      );
  }

  Future<void> _sendNonFatalTest() async {
    try {
      await ref
          .read(telemetryServiceProvider)
          .recordNonFatal(
            Exception('Simulasi non-fatal telemetry untuk uji beta v1.2.0+3'),
          );
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          key: Key('non_fatal_snackbar'),
          content: Text('Uji non-fatal Crashlytics v1.2.0+3 telah dikirim.'),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Campus Notification App'),
        actions: [
          IconButton(
            key: const Key('beta_feedback_button'),
            icon: const Icon(Icons.feedback_outlined),
            tooltip: 'Kirim Beta Feedback',
            onPressed: _sendBetaFeedback,
          ),
          IconButton(
            key: const Key('non_fatal_test_button'),
            icon: const Icon(Icons.bug_report_outlined),
            tooltip: 'Uji Non-Fatal Telemetry',
            onPressed: _sendNonFatalTest,
          ),
          IconButton(
            key: const Key('open_ai_chat_button'),
            icon: const Icon(Icons.auto_awesome),
            tooltip: 'Asisten Kampus AI',
            onPressed: _openAiChat,
          ),
          IconButton(
            key: const Key('logout_button'),
            icon: const Icon(Icons.logout),
            tooltip: 'Keluar',
            onPressed: _logout,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('fab_tanya_ai'),
        onPressed: _openAiChat,
        icon: const Icon(Icons.auto_awesome),
        label: const Text('Tanya AI'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SearchInputBar(
              controller: _searchController,
              onReset: _resetSearch,
            ),
            const SizedBox(height: 16),
            Expanded(
              child: RepaintBoundary(
                child: _AnnouncementListBody(
                  scrollController: _scrollController,
                  onResetSearch: _resetSearch,
                ),
              ),
            ),
            if (kDebugMode) ...[
              const SizedBox(height: 8),
              const RepaintBoundary(child: _DebugFcmCard()),
            ],
          ],
        ),
      ),
    );
  }
}

/// Hanya rebuild ketika status kosong/terisi pada query berubah.
class _SearchInputBar extends ConsumerWidget {
  const _SearchInputBar({required this.controller, required this.onReset});

  final TextEditingController controller;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasQuery = ref.watch(searchQueryProvider.select((q) => q.isNotEmpty));

    return TextField(
      key: const Key('search_announcement_field'),
      controller: controller,
      onChanged: ref.read(searchQueryProvider.notifier).update,
      decoration: InputDecoration(
        hintText: 'Cari judul atau kategori pengumuman...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: hasQuery
            ? IconButton(
                key: const Key('clear_search_button'),
                icon: const Icon(Icons.clear),
                onPressed: onReset,
              )
            : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
      ),
    );
  }
}

class _AnnouncementListBody extends ConsumerWidget {
  const _AnnouncementListBody({
    required this.scrollController,
    required this.onResetSearch,
  });

  final ScrollController scrollController;
  final VoidCallback onResetSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(searchQueryProvider);
    if (query.trim().isEmpty) {
      final paged = ref.watch(paginatedAnnouncementsProvider);
      if (paged.isInitialLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (paged.error != null && paged.items.isEmpty) {
        return Center(child: Text('Gagal memuat pengumuman: ${paged.error}'));
      }
      return ListView.builder(
        key: const Key('paginated_announcement_list'),
        controller: scrollController,
        scrollCacheExtent: const ScrollCacheExtent.pixels(300),
        itemCount: paged.items.length + (paged.isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == paged.items.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final item = paged.items[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _AnnouncementCard(announcement: item),
          );
        },
      );
    }

    final announcementsAsync = ref.watch(filteredAnnouncementsProvider);
    return announcementsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) =>
          Center(child: Text('Gagal memuat pengumuman: $error')),
      data: (items) {
        if (items.isEmpty) {
          return _EmptySearchState(query: query, onReset: onResetSearch);
        }
        return ListView.builder(
          scrollCacheExtent: const ScrollCacheExtent.pixels(300),
          itemCount: items.length,
          itemBuilder: (context, index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _AnnouncementCard(announcement: items[index]),
            );
          },
        );
      },
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({required this.announcement});

  final Announcement announcement;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Card(
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => context.go(Routes.announcementPath(announcement.id)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          announcement.category,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue.shade800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        announcement.date,
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  announcement.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  announcement.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptySearchState extends StatelessWidget {
  const _EmptySearchState({required this.query, required this.onReset});

  final String query;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('empty_search_state'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off, size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            const Text(
              'Pengumuman tidak ditemukan',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Tidak ada hasil yang cocok untuk "$query".',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('reset_search_button'),
              onPressed: onReset,
              icon: const Icon(Icons.refresh),
              label: const Text('Reset Pencarian'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Terisolasi dari rebuild search & pagination list.
class _DebugFcmCard extends ConsumerStatefulWidget {
  const _DebugFcmCard();

  @override
  ConsumerState<_DebugFcmCard> createState() => _DebugFcmCardState();
}

class _DebugFcmCardState extends ConsumerState<_DebugFcmCard> {
  String _token = '(belum ada)';
  String? _lastLog;

  String _mask(String t) => t.length > 12 ? '${t.substring(0, 12)}...' : t;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _initToken();
    });
  }

  Future<void> _initToken() async {
    try {
      final initFcmToken = ref.read(fcmTokenInitializerProvider);
      await initFcmToken(
        onToken: (token) async {
          if (!mounted) return;
          final now = DateTime.now();
          final time =
              '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
          setState(() {
            _token = _mask(token);
            _lastLog = '$time token dikirim ke POST /devices: ${_mask(token)}';
          });
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _lastLog = 'Gagal ambil token: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 132),
      child: Card(
        color: Colors.grey.shade100,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'DEBUG FCM — token: $_token',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (_lastLog != null) ...[
                const SizedBox(height: 2),
                Text(
                  _lastLog!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
