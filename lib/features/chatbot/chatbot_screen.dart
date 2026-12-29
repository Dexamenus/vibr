import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/network/api_exception.dart';
import '../../core/state/app_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/top_toast.dart';
import 'chat_repository.dart';
import 'chat_sidebar.dart';
import 'chatbot_avatar.dart';

export 'chatbot_avatar.dart';

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({
    super.key,
    this.controller,
    this.repository,
    this.pickImage,
  });

  final AppController? controller;
  final ChatRepository? repository;
  final Future<XFile?> Function()? pickImage;

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  static const _maxImageBytes = 5 * 1024 * 1024; // sama dengan batas server
  static const _sidebarWidth = 300.0;
  static const _wideLayoutWidth = 900.0;
  static const _quickPrompts = [
    'Apa itu Vibr?',
    'Cara menghubungkan Instagram',
    'Cara menjadwalkan postingan',
    'Apakah Vibr gratis?',
  ];

  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];
  late final ChatRepository _repository = widget.repository ?? ChatRepository();
  String? _conversationId;
  bool _isReplying = false;
  Uint8List? _image;

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  List<ChatConversation>? _conversations;
  bool _historyFailed = false;
  int _historyRequest = 0;

  // Naik setiap kali percakapan diganti, supaya balasan yang terlambat datang
  // tidak masuk ke percakapan lain.
  int _session = 0;

  @override
  void initState() {
    super.initState();
    _messageController.addListener(() => setState(() {}));
    _loadHistory();
  }

  @override
  void dispose() {
    if (widget.repository == null) _repository.close();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _resetChat() {
    _scaffoldKey.currentState?.closeDrawer();
    setState(() {
      _session++;
      _conversationId = null;
      _isReplying = false;
      _image = null;
      _messages.clear();
    });
    _scrollToBottom();
  }

  Future<void> _sendMessage([String? presetText]) async {
    final typed = (presetText ?? _messageController.text).trim();
    final image = _image;
    if ((typed.isEmpty && image == null) || _isReplying) return;
    final text = typed.isEmpty
        ? VibrLocalizations.text(context, 'Jelaskan gambar ini.')
        : typed;

    if (presetText == null) {
      _messageController.clear();
    }
    FocusScope.of(context).unfocus();

    setState(() {
      _messages.add(
        _ChatMessage(
          id: 'user-${DateTime.now().microsecondsSinceEpoch}',
          text: text,
          image: image,
          isUser: true,
          timestamp: DateTime.now(),
        ),
      );
      _image = null;
      _isReplying = true;
    });
    _scrollToBottom();

    final session = _session;
    try {
      final result = await _repository.send(
        text,
        conversationId: _conversationId,
        image: image,
      );
      if (mounted) _loadHistory();
      if (!mounted || session != _session) return;
      setState(() {
        _conversationId = result.conversationId;
        _messages.add(
          _ChatMessage(
            id: 'bot-${DateTime.now().microsecondsSinceEpoch}',
            text: result.reply,
            isUser: false,
            timestamp: DateTime.now(),
          ),
        );
        _isReplying = false;
      });
      _scrollToBottom();
    } catch (error) {
      if (!mounted || session != _session) return;
      // Kembalikan pesan ke kolom input supaya bisa dikirim ulang.
      setState(() {
        _messages.removeLast();
        _isReplying = false;
        _image ??= image;
      });
      if (_messageController.text.isEmpty) _messageController.text = typed;
      _showError(error);
    }
  }

  Future<void> _addImage() async {
    try {
      final picked =
          await (widget.pickImage?.call() ??
              // Diperkecil supaya cepat terkirim; cukup jelas untuk dibaca AI.
              ImagePicker().pickImage(
                source: ImageSource.gallery,
                maxWidth: 1600,
                maxHeight: 1600,
                imageQuality: 85,
              ));
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      if (bytes.length > _maxImageBytes) {
        _showError(const ApiException(message: 'Ukuran gambar maksimal 5 MB.'));
        return;
      }
      setState(() => _image = bytes);
    } on PlatformException catch (_) {
      if (!mounted) return;
      _showError(const ApiException(message: 'Tidak dapat membuka galeri.'));
    }
  }

  void _showError(Object error) {
    showTopToast(
      context,
      message: error is ApiException
          ? error.message
          : 'Asisten AI sedang tidak tersedia.',
      icon: Icons.error_outline_rounded,
      iconColor: AppColors.red,
    );
  }

  Future<void> _loadHistory() async {
    final request = ++_historyRequest;
    try {
      final conversations = await _repository.conversations();
      if (!mounted || request != _historyRequest) return;
      setState(() {
        _conversations = conversations;
        _historyFailed = false;
      });
    } catch (_) {
      if (!mounted || request != _historyRequest) return;
      setState(() => _historyFailed = true);
    }
  }

  Future<void> _openConversation(ChatConversation selected) async {
    _scaffoldKey.currentState?.closeDrawer();
    if (selected.id == _conversationId) return;

    final session = ++_session;
    setState(() {
      _isReplying = true;
      _image = null;
    });
    try {
      final history = await _repository.messages(selected.id);
      if (!mounted || session != _session) return;
      setState(() {
        _conversationId = selected.id;
        _messages
          ..clear()
          ..addAll([
            for (final item in history)
              _ChatMessage(
                id: item.id,
                text: item.content,
                image: item.image,
                isUser: item.isUser,
                timestamp: item.createdAt,
              ),
          ]);
        _isReplying = false;
      });
      _scrollToBottom();
    } catch (error) {
      if (!mounted || session != _session) return;
      setState(() => _isReplying = false);
      _showError(error);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _copyMessage(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showTopToast(context, message: 'Pesan disalin ke clipboard.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final t = (String value) => VibrLocalizations.text(context, value);
    final showWelcome = _messages.isEmpty && !_isReplying;

    final isWide = MediaQuery.sizeOf(context).width >= _wideLayoutWidth;
    final sidebar = ChatSidebar(
      conversations: _conversations,
      hasError: _historyFailed,
      selectedId: _conversationId,
      onNewChat: _resetChat,
      onSelected: _openConversation,
      onRetry: _loadHistory,
    );

    final chat = Scaffold(
      key: _scaffoldKey,
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: isWide ? null : Drawer(width: _sidebarWidth, child: sidebar),
      onDrawerChanged: (isOpen) {
        if (isOpen) _loadHistory();
      },
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        titleSpacing: isWide ? 20 : 0,
        leading: isWide
            ? null
            : IconButton(
                key: const ValueKey('chatbot-history'),
                tooltip: t('Riwayat percakapan'),
                icon: const Icon(Icons.menu_rounded),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
        title: Row(
          children: [
            const ChatbotAvatar(size: 40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t('Asisten AI Vibr'),
                    style: theme.textTheme.titleMedium?.copyWith(fontSize: 15),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: AppColors.teal,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          t('Siap membantu seputar Vibr'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                            color: colors.onSurfaceVariant,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (!isWide)
            IconButton(
              key: const ValueKey('chatbot-clear'),
              tooltip: t('Chat baru'),
              icon: const Icon(Icons.edit_square),
              onPressed: _resetChat,
            ),
          IconButton(
            key: const ValueKey('chatbot-close'),
            tooltip: t('Tutup'),
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.maybePop(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: SizedBox(
            width: constraints.maxWidth.clamp(0, 720).toDouble(),
            child: Column(
              children: [
                Divider(height: 1, color: theme.dividerColor),
                Expanded(
                  child: showWelcome
                      ? _WelcomeView(
                          controller: widget.controller,
                          prompts: _quickPrompts,
                          onPrompt: _sendMessage,
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: EdgeInsets.symmetric(
                            horizontal: constraints.maxWidth < 420 ? 14 : 20,
                            vertical: 16,
                          ),
                          itemCount: _messages.length + (_isReplying ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index == _messages.length) {
                              return const _TypingBubble();
                            }
                            final message = _messages[index];
                            return _ChatBubble(
                              message: message,
                              showDisclaimer:
                                  !message.isUser &&
                                  index == _messages.length - 1,
                              onCopy: message.isUser
                                  ? null
                                  : () => _copyMessage(message.text),
                            );
                          },
                        ),
                ),
                _ChatComposer(
                  controller: _messageController,
                  enabled: !_isReplying,
                  image: _image,
                  onAddImage: _addImage,
                  onRemoveImage: () => setState(() => _image = null),
                  onSend: _sendMessage,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (!isWide) return chat;
    return Row(
      children: [
        SizedBox(width: _sidebarWidth, child: sidebar),
        VerticalDivider(width: 1, color: theme.dividerColor),
        Expanded(child: chat),
      ],
    );
  }
}

class _ChatMessage {
  const _ChatMessage({
    required this.id,
    required this.text,
    this.image,
    required this.isUser,
    required this.timestamp,
  });

  final String id;
  final String text;
  final Uint8List? image;
  final bool isUser;
  final DateTime timestamp;
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.message,
    required this.showDisclaimer,
    this.onCopy,
  });

  final _ChatMessage message;
  final bool showDisclaimer;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final time = DateFormat('HH:mm').format(message.timestamp);
    final isUser = message.isUser;

    final bubble = Container(
      constraints: const BoxConstraints(maxWidth: 460),
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 9),
      decoration: BoxDecoration(
        color: isUser ? colors.primary : colors.surface,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(isUser ? 18 : 5),
          bottomRight: Radius.circular(isUser ? 5 : 18),
        ),
        border: isUser ? null : Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (message.image != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              // Ukuran tetap supaya posisi scroll tidak bergeser saat gambar
              // selesai dimuat.
              child: Image.memory(
                message.image!,
                width: 220,
                height: 220,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const _BrokenImage(),
              ),
            ),
            const SizedBox(height: 8),
          ],
          SelectableText(
            message.text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: isUser ? colors.onPrimary : colors.onSurface,
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                time,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: isUser
                      ? colors.onPrimary.withValues(alpha: 0.72)
                      : colors.onSurfaceVariant,
                  fontSize: 10,
                ),
              ),
              if (onCopy != null) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: onCopy,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      Icons.copy_rounded,
                      size: 13,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    final row = Row(
      mainAxisAlignment: isUser
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (!isUser) ...[
          const Padding(
            padding: EdgeInsets.only(right: 8, bottom: 2),
            child: ChatbotAvatar(size: 32),
          ),
        ],
        Flexible(child: bubble),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row,
          if (showDisclaimer)
            Padding(
              // Sejajar dengan balon: lebar avatar 32 + jarak 8.
              padding: const EdgeInsets.only(left: 40, top: 8),
              child: Text(
                VibrLocalizations.text(
                  context,
                  'Asisten AI bisa saja keliru. Cek kembali info penting.',
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Layar awal percakapan: menyapa akun yang login dan menawarkan pertanyaan.
class _WelcomeView extends StatelessWidget {
  const _WelcomeView({
    required this.controller,
    required this.prompts,
    required this.onPrompt,
  });

  final AppController? controller;
  final List<String> prompts;
  final ValueChanged<String> onPrompt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    String t(String value) => VibrLocalizations.text(context, value);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: ChatbotAvatar(size: 72),
            ),
            const SizedBox(height: 16),
            // Nama bisa baru selesai dimuat setelah layar ini terbuka.
            ListenableBuilder(
              listenable: Listenable.merge([controller]),
              builder: (context, _) {
                final name = (controller?.user?.name ?? '')
                    .trim()
                    .split(RegExp(r'\s+'))
                    .first;
                return Text(
                  '${t('Halo')}${name.isEmpty ? '' : ', $name'}! 👋\n'
                  '${t('Ada yang bisa kubantu?')}',
                  key: const ValueKey('chatbot-greeting'),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            for (final prompt in prompts)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OutlinedButton(
                  onPressed: () => onPrompt(t(prompt)),
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    minimumSize: const Size.fromHeight(48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    foregroundColor: colors.onSurface,
                    side: BorderSide(color: theme.dividerColor),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(t(prompt)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const Padding(
            padding: EdgeInsets.only(right: 8, bottom: 2),
            child: ChatbotAvatar(size: 32),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(5),
                bottomRight: Radius.circular(18),
              ),
              border: Border.all(color: theme.dividerColor),
            ),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, (index) {
                  final phase = (_controller.value + index * 0.2) % 1.0;
                  final opacity = (0.3 + 0.7 * (1 - (phase - 0.5).abs() * 2))
                      .clamp(0.3, 1.0);
                  return Container(
                    width: 6,
                    height: 6,
                    margin: EdgeInsets.only(right: index < 2 ? 5 : 0),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: opacity),
                      shape: BoxShape.circle,
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatComposer extends StatelessWidget {
  const _ChatComposer({
    required this.controller,
    required this.enabled,
    required this.image,
    required this.onAddImage,
    required this.onRemoveImage,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool enabled;
  final Uint8List? image;
  final VoidCallback onAddImage;
  final VoidCallback onRemoveImage;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final canSend =
        enabled && (controller.text.trim().isNotEmpty || image != null);
    final t = (String value) => VibrLocalizations.text(context, value);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (image != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              image!,
                              key: const ValueKey('chatbot-image-preview'),
                              width: 72,
                              height: 72,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const _BrokenImage(),
                            ),
                          ),
                          Positioned(
                            top: -10,
                            right: -10,
                            child: IconButton.filled(
                              key: const ValueKey('chatbot-remove-image'),
                              tooltip: t('Hapus gambar'),
                              onPressed: onRemoveImage,
                              iconSize: 14,
                              constraints: const BoxConstraints.tightFor(
                                width: 26,
                                height: 26,
                              ),
                              padding: EdgeInsets.zero,
                              style: IconButton.styleFrom(
                                backgroundColor: colors.onSurface,
                                foregroundColor: colors.surface,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      IconButton(
                        key: const ValueKey('chatbot-add-image'),
                        tooltip: t('Tambah gambar'),
                        onPressed: enabled ? onAddImage : null,
                        icon: const Icon(Icons.add_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: colors.surfaceContainerHighest,
                          foregroundColor: colors.onSurface,
                          fixedSize: const Size(44, 44),
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          key: const ValueKey('chatbot-input'),
                          controller: controller,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) {
                            if (canSend) onSend();
                          },
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurface,
                            fontSize: 14,
                          ),
                          decoration: InputDecoration(
                            hintText: t('Tanya apa saja, atau kirim gambar...'),
                            filled: false,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 13,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('chatbot-send'),
                        tooltip: t('Kirim'),
                        onPressed: canSend ? onSend : null,
                        icon: const Icon(Icons.arrow_upward_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: colors.primary,
                          foregroundColor: colors.onPrimary,
                          disabledBackgroundColor:
                              colors.surfaceContainerHighest,
                          disabledForegroundColor: colors.onSurfaceVariant,
                          fixedSize: const Size(44, 44),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrokenImage extends StatelessWidget {
  const _BrokenImage();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 72,
    height: 72,
    child: Icon(Icons.broken_image_outlined),
  );
}
