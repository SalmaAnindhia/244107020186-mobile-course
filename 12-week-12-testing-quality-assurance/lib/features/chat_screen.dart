// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../routes.dart';
import 'ai_chat/presentation/providers/ai_chat_providers.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _submit([String? preset]) async {
    final text = (preset ?? _inputController.text).trim();
    if (text.isEmpty) return;
    if (preset == null) _inputController.clear();

    await ref.read(aiChatControllerProvider.notifier).sendMessage(text);
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _showApiKeyDialog() async {
    final controller = TextEditingController();
    final saved = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Atur API Key AI'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'API key disimpan terenkripsi di flutter_secure_storage, tidak pernah di kode sumber.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('api_key_input'),
              controller: controller,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Gemini API Key',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            key: const Key('save_api_key_button'),
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (saved != null && saved.isNotEmpty) {
      await ref.read(aiChatControllerProvider.notifier).saveApiKey(saved);
    }
  }

  Future<void> _showFallbackDialog(String error, String failedPrompt) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('ai_fallback_dialog'),
        title: const Text('Layanan AI Sibuk'),
        content: Text(
          '$error\n\nCoba lagi nanti atau gunakan mode offline berbasis data pengumuman lokal.',
        ),
        actions: [
          TextButton(
            key: const Key('fallback_retry_button'),
            onPressed: () {
              Navigator.of(dialogContext).pop();
              ref.read(aiChatControllerProvider.notifier).clearError();
              _submit(failedPrompt);
            },
            child: const Text('Coba Lagi'),
          ),
          ElevatedButton(
            key: const Key('fallback_offline_button'),
            onPressed: () {
              Navigator.of(dialogContext).pop();
              ref
                  .read(aiChatControllerProvider.notifier)
                  .respondWithOfflineFallback(failedPrompt);
            },
            child: const Text('Gunakan Mode Offline'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AiChatState>(aiChatControllerProvider, (prev, next) {
      final err = next.errorMessage;
      final prompt = next.lastFailedPrompt;
      if (err != null && prompt != null && err != prev?.errorMessage) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showFallbackDialog(err, prompt);
        });
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Asisten Kampus AI'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(Routes.home);
            }
          },
        ),
        actions: [_ChatAppBarActions(onOpenKeyDialog: _showApiKeyDialog)],
      ),
      body: Column(
        children: [
          const _PrivacyBanner(),
          Expanded(
            child: RepaintBoundary(
              child: _ChatMessageList(
                scrollController: _scrollController,
                onSelectPrompt: _submit,
              ),
            ),
          ),
          _ChatInputBar(controller: _inputController, onSubmit: _submit),
        ],
      ),
    );
  }
}

class _ChatAppBarActions extends ConsumerWidget {
  const _ChatAppBarActions({required this.onOpenKeyDialog});

  final VoidCallback onOpenKeyDialog;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasApiKey = ref.watch(
      aiChatControllerProvider.select((s) => s.hasApiKey),
    );
    final hasMessages = ref.watch(
      aiChatControllerProvider.select((s) => s.messages.isNotEmpty),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: const Key('api_key_settings_button'),
          icon: Icon(
            hasApiKey ? Icons.verified_user : Icons.key,
            color: hasApiKey ? Colors.green : null,
          ),
          tooltip: 'Atur API Key',
          onPressed: onOpenKeyDialog,
        ),
        if (hasMessages)
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Bersihkan Chat',
            onPressed: ref.read(aiChatControllerProvider.notifier).clearChat,
          ),
      ],
    );
  }
}

class _PrivacyBanner extends ConsumerWidget {
  const _PrivacyBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasApiKey = ref.watch(
      aiChatControllerProvider.select((s) => s.hasApiKey),
    );

    return Container(
      width: double.infinity,
      color: Colors.blue.shade50,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Icon(Icons.shield_outlined, size: 16, color: Colors.blue.shade800),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              hasApiKey
                  ? 'API Key aman tersimpan • Data sensitif (email/HP/NIK) disensor otomatis'
                  : 'API Key belum diatur • Ketuk ikon kunci atau pakai Mode Offline',
              style: TextStyle(fontSize: 12, color: Colors.blue.shade900),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatMessageList extends ConsumerWidget {
  const _ChatMessageList({
    required this.scrollController,
    required this.onSelectPrompt,
  });

  final ScrollController scrollController;
  final void Function(String prompt) onSelectPrompt;

  static const _quickPrompts = [
    'Kapan batas akhir pengisian KRS?',
    'Ada info webinar mobile apa?',
    'Ruang kuliah Pemrograman Mobile pindah ke mana?',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(
      aiChatControllerProvider.select((s) => s.messages),
    );

    if (messages.isEmpty) {
      return _EmptyChatView(
        prompts: _quickPrompts,
        onSelectPrompt: onSelectPrompt,
      );
    }

    return ListView.builder(
      controller: scrollController,
      scrollCacheExtent: const ScrollCacheExtent.pixels(250),
      padding: const EdgeInsets.all(16),
      itemCount: messages.length,
      itemBuilder: (context, index) => _ChatBubble(message: messages[index]),
    );
  }
}

class _ChatInputBar extends ConsumerWidget {
  const _ChatInputBar({required this.controller, required this.onSubmit});

  final TextEditingController controller;
  final Future<void> Function([String? preset]) onSubmit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoading = ref.watch(
      aiChatControllerProvider.select((s) => s.isLoading),
    );

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          border: Border(top: BorderSide(color: Colors.grey.shade300)),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('chat_input_field'),
                controller: controller,
                enabled: !isLoading,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSubmit(),
                decoration: InputDecoration(
                  hintText: 'Tanya seputar pengumuman kampus...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const Key('chat_send_button'),
              onPressed: isLoading ? null : onSubmit,
              icon: isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyChatView extends StatelessWidget {
  const _EmptyChatView({required this.prompts, required this.onSelectPrompt});

  final List<String> prompts;
  final void Function(String prompt) onSelectPrompt;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_awesome,
              size: 48,
              color: Colors.blueAccent.shade200,
            ),
            const SizedBox(height: 12),
            const Text(
              'Asisten Pengumuman Kampus',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Tanyakan jadwal kuliah, batas KRS, atau info webinar berdasarkan pengumuman resmi.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: prompts
                  .map(
                    (p) => ActionChip(
                      label: Text(p, style: const TextStyle(fontSize: 12)),
                      onPressed: () => onSelectPrompt(p),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    return RepaintBoundary(
      child: Align(
        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 320),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isUser ? Colors.blueAccent : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(14),
            border: isUser ? null : Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isUser && (message.isFallback || message.fromCache))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    message.isFallback ? 'Mode Offline' : 'Dari Cache Lokal',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: message.isFallback
                          ? Colors.orange.shade800
                          : Colors.green.shade700,
                    ),
                  ),
                ),
              if (message.isStreaming && message.text.isEmpty)
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 8),
                    Text('Mengetik jawaban...', style: TextStyle(fontSize: 13)),
                  ],
                )
              else
                Text(
                  message.isStreaming ? '${message.text} ▍' : message.text,
                  style: TextStyle(
                    fontSize: 14,
                    color: isUser ? Colors.white : Colors.black87,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
