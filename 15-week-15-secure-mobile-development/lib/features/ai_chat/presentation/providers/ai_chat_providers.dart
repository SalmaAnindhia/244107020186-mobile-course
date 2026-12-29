import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../ai/ai_service.dart';
import '../../../announcements/presentation/providers/announcement_providers.dart';

class ChatMessage {
  const ChatMessage({
    required this.isUser,
    required this.text,
    this.isStreaming = false,
    this.isFallback = false,
    this.fromCache = false,
  });

  final bool isUser;
  final String text;
  final bool isStreaming;
  final bool isFallback;
  final bool fromCache;

  ChatMessage copyWith({
    String? text,
    bool? isStreaming,
    bool? isFallback,
    bool? fromCache,
  }) {
    return ChatMessage(
      isUser: isUser,
      text: text ?? this.text,
      isStreaming: isStreaming ?? this.isStreaming,
      isFallback: isFallback ?? this.isFallback,
      fromCache: fromCache ?? this.fromCache,
    );
  }
}

class AiChatState {
  const AiChatState({
    this.messages = const [],
    this.isLoading = false,
    this.hasApiKey = false,
    this.errorMessage,
    this.lastFailedPrompt,
  });

  final List<ChatMessage> messages;
  final bool isLoading;
  final bool hasApiKey;
  final String? errorMessage;
  final String? lastFailedPrompt;

  AiChatState copyWith({
    List<ChatMessage>? messages,
    bool? isLoading,
    bool? hasApiKey,
    String? errorMessage,
    String? lastFailedPrompt,
    bool clearError = false,
  }) {
    return AiChatState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      hasApiKey: hasApiKey ?? this.hasApiKey,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastFailedPrompt: clearError
          ? null
          : (lastFailedPrompt ?? this.lastFailedPrompt),
    );
  }
}

final aiKeyStoreProvider = Provider<AiKeyStore>(
  (_) => const SecureAiKeyStore(),
);

final aiServiceProvider = Provider<AiService>(
  (ref) => AiService(keyStore: ref.watch(aiKeyStoreProvider)),
);

final aiChatControllerProvider = NotifierProvider<AiChatNotifier, AiChatState>(
  AiChatNotifier.new,
);

class AiChatNotifier extends Notifier<AiChatState> {
  @override
  AiChatState build() {
    Future.microtask(refreshApiKeyStatus);
    return const AiChatState();
  }

  Future<void> refreshApiKeyStatus() async {
    final hasKey = await ref.read(aiServiceProvider).hasApiKey();
    if (!ref.mounted) return;
    state = state.copyWith(hasApiKey: hasKey);
  }

  Future<void> saveApiKey(String key) async {
    await ref.read(aiServiceProvider).saveApiKey(key);
    if (!ref.mounted) return;
    state = state.copyWith(hasApiKey: key.trim().isNotEmpty, clearError: true);
  }

  Future<void> clearApiKey() async {
    await ref.read(aiServiceProvider).clearApiKey();
    if (!ref.mounted) return;
    state = state.copyWith(hasApiKey: false);
  }

  Future<void> sendMessage(String rawInput) async {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty || state.isLoading) return;

    final sanitizedPreview = AiService.sanitizeUserPrompt(trimmed);
    final updated = [
      ...state.messages,
      ChatMessage(isUser: true, text: sanitizedPreview),
      const ChatMessage(isUser: false, text: '', isStreaming: true),
    ];

    state = state.copyWith(
      messages: updated,
      isLoading: true,
      clearError: true,
    );

    try {
      final announcements = await ref.read(announcementsListProvider.future);
      final stream = ref
          .read(aiServiceProvider)
          .askStream(trimmed, announcements: announcements);

      await for (final chunk in stream) {
        if (!ref.mounted) return;
        final list = [...state.messages];
        list[list.length - 1] = ChatMessage(
          isUser: false,
          text: chunk.text,
          isStreaming: true,
          fromCache: chunk.fromCache,
        );
        state = state.copyWith(messages: list);
      }

      if (!ref.mounted) return;
      final doneList = [...state.messages];
      final last = doneList.last;
      doneList[doneList.length - 1] = last.copyWith(isStreaming: false);
      state = state.copyWith(messages: doneList, isLoading: false);
    } catch (e) {
      if (!ref.mounted) return;
      final cleanedList = [...state.messages];
      if (cleanedList.isNotEmpty && !cleanedList.last.isUser) {
        cleanedList.removeLast();
      }
      state = state.copyWith(
        messages: cleanedList,
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
        lastFailedPrompt: trimmed,
      );
    }
  }

  Future<void> respondWithOfflineFallback(String question) async {
    final announcements = await ref.read(announcementsListProvider.future);
    if (!ref.mounted) return;
    final reply = ref
        .read(aiServiceProvider)
        .fallbackReply(question, announcements: announcements);

    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(isUser: false, text: reply, isFallback: true),
      ],
      isLoading: false,
      clearError: true,
    );
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  void clearChat() {
    state = state.copyWith(messages: const [], clearError: true);
  }
}
