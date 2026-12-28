import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/state/app_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/top_toast.dart';

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key, this.controller});

  final AppController? controller;

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  static const _quickPrompts = [
    'Ide konten hari ini',
    'Buat caption Instagram',
    'Tips jadwal posting',
    'Strategi branding',
  ];

  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _isReplying = false;
  Timer? _replyTimer;

  @override
  void initState() {
    super.initState();
    _messageController.addListener(() => setState(() {}));
    _seedWelcomeMessage();
  }

  @override
  void dispose() {
    _replyTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String get _brandName {
    final name = widget.controller?.brandName.trim();
    if (name == null || name.isEmpty || name == 'Merek Anda') {
      return 'brand kamu';
    }
    return name;
  }

  String? get _brandIndustry {
    final industry = widget.controller?.brandIndustry.trim();
    if (industry == null ||
        industry.isEmpty ||
        industry == 'Belum dipilih' ||
        industry == 'Pilih industri') {
      return null;
    }
    return industry;
  }

  void _seedWelcomeMessage() {
    _messages
      ..clear()
      ..add(
        _ChatMessage(
          id: 'welcome-${DateTime.now().microsecondsSinceEpoch}',
          text:
              'Halo! Aku Asisten AI Vibr ✨\nAda yang bisa kubantu untuk konten $_brandName hari ini? Pilih topik cepat di bawah atau tulis pertanyaanmu.',
          isUser: false,
          timestamp: DateTime.now(),
        ),
      );
  }

  void _resetChat() {
    _replyTimer?.cancel();
    setState(() {
      _isReplying = false;
      _seedWelcomeMessage();
    });
    _scrollToBottom();
  }

  void _sendMessage([String? presetText]) {
    final text = (presetText ?? _messageController.text).trim();
    if (text.isEmpty || _isReplying) return;

    if (presetText == null) {
      _messageController.clear();
    }
    FocusScope.of(context).unfocus();

    setState(() {
      _messages.add(
        _ChatMessage(
          id: 'user-${DateTime.now().microsecondsSinceEpoch}',
          text: text,
          isUser: true,
          timestamp: DateTime.now(),
        ),
      );
      _isReplying = true;
    });
    _scrollToBottom();

    _replyTimer?.cancel();
    _replyTimer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      final reply = _generatePreviewReply(text);
      setState(() {
        _messages.add(
          _ChatMessage(
            id: 'bot-${DateTime.now().microsecondsSinceEpoch}',
            text: reply,
            isUser: false,
            timestamp: DateTime.now(),
          ),
        );
        _isReplying = false;
      });
      _scrollToBottom();
    });
  }

  String _generatePreviewReply(String input) {
    final lower = input.toLowerCase();
    final industryText = _brandIndustry != null
        ? ' di bidang $_brandIndustry'
        : '';

    if (lower.contains('caption') || lower.contains('teks')) {
      return 'Ini draf caption yang bisa kamu pakai untuk $_brandName$industryText:\n\n'
          '"Mulai hari dengan inspirasi baru bareng $_brandName ✨ Detail kecil yang konsisten selalu membawa hasil besar. Menurutmu, mana favoritmu?"\n\n'
          'Hashtag saran: #VibrApp #KontenKreatif #StrategiKonten';
    }

    if (lower.contains('ide') || lower.contains('konten')) {
      return '3 ide konten cepat untuk $_brandName$industryText:\n\n'
          '1. Behind the scenes — tunjukkan proses di balik layar yang autentik.\n'
          '2. Karosel tips — 3 poin singkat yang mudah disimpan audiens.\n'
          '3. Polling di Story — ajak pengikut memilih produk atau tema berikutnya.';
    }

    if (lower.contains('jadwal') || lower.contains('posting')) {
      return 'Saran jadwal posting umum untuk menjangkau lebih banyak audiens:\n\n'
          '• Senin–Jumat: 11.30–13.00 atau 18.30–20.30\n'
          '• Akhir pekan: 09.30–11.00\n\n'
          'Kamu bisa langsung atur jadwalnya di tab Jadwal pada menu bawah.';
    }

    if (lower.contains('brand') ||
        lower.contains('strategi') ||
        lower.contains('logo')) {
      return 'Tips memperkuat identitas $_brandName$industryText:\n\n'
          '• Jaga konsistensi warna & gaya bahasa di setiap postingan.\n'
          '• Gunakan 3 pilar konten: Edukasi, Inspirasi, dan Interaksi.\n'
          '• Perbarui profil merekmu kapan saja lewat Profil → Setup Brand.';
    }

    return 'Terima kasih atas pertanyaannya tentang "$input"!\n\n'
        'Saat ini chatbot masih berjalan dalam mode tampilan pratinjau. '
        'Coba tanyakan seputar ide konten, caption Instagram, jadwal posting, '
        'atau strategi branding untuk $_brandName.';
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
    final showQuickPrompts = _messages.length <= 1 && !_isReplying;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                color: colors.primary,
                size: 19,
              ),
            ),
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
                          t('Siap membantu ide & strategi'),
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
          IconButton(
            key: const ValueKey('chatbot-clear'),
            tooltip: t('Percakapan baru'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _resetChat,
          ),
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
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: EdgeInsets.fromLTRB(
                      constraints.maxWidth < 420 ? 14 : 20,
                      16,
                      constraints.maxWidth < 420 ? 14 : 20,
                      16,
                    ),
                    itemCount:
                        _messages.length +
                        (_isReplying ? 1 : 0) +
                        (showQuickPrompts ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index < _messages.length) {
                        final message = _messages[index];
                        return _ChatBubble(
                          message: message,
                          onCopy: message.isUser
                              ? null
                              : () => _copyMessage(message.text),
                        );
                      }
                      if (showQuickPrompts && index == _messages.length) {
                        return _QuickPromptSection(
                          prompts: _quickPrompts,
                          onTap: _sendMessage,
                        );
                      }
                      return const _TypingBubble();
                    },
                  ),
                ),
                _ChatComposer(
                  controller: _messageController,
                  enabled: !_isReplying,
                  onSend: _sendMessage,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatMessage {
  const _ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.timestamp,
  });

  final String id;
  final String text;
  final bool isUser;
  final DateTime timestamp;
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message, this.onCopy});

  final _ChatMessage message;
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

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(right: 8, bottom: 2),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                color: colors.primary,
                size: 14,
              ),
            ),
          ],
          Flexible(child: bubble),
        ],
      ),
    );
  }
}

class _QuickPromptSection extends StatelessWidget {
  const _QuickPromptSection({required this.prompts, required this.onTap});

  final List<String> prompts;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final t = (String value) => VibrLocalizations.text(context, value);

    return Padding(
      padding: const EdgeInsets.only(left: 36, top: 2, bottom: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final prompt in prompts)
            ActionChip(
              label: Text(
                t(prompt),
                style: TextStyle(
                  color: colors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              backgroundColor: colors.primary.withValues(alpha: 0.08),
              side: BorderSide(color: colors.primary.withValues(alpha: 0.25)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              onPressed: () => onTap(t(prompt)),
            ),
        ],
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
          Container(
            width: 28,
            height: 28,
            margin: const EdgeInsets.only(right: 8, bottom: 2),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.auto_awesome_rounded,
              color: colors.primary,
              size: 14,
            ),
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
    required this.onSend,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final canSend = enabled && controller.text.trim().isNotEmpty;
    final t = (String value) => VibrLocalizations.text(context, value);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: theme.dividerColor)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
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
                    hintText: t('Tulis pesan untuk Asisten AI...'),
                    filled: true,
                    fillColor: theme.scaffoldBackgroundColor,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide(color: theme.dividerColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide(color: theme.dividerColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide(color: colors.primary, width: 1.4),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 46,
                height: 46,
                child: Material(
                  color: canSend
                      ? colors.primary
                      : colors.surfaceContainerHighest,
                  shape: const CircleBorder(),
                  child: InkWell(
                    key: const ValueKey('chatbot-send'),
                    customBorder: const CircleBorder(),
                    onTap: canSend ? onSend : null,
                    child: Icon(
                      Icons.send_rounded,
                      size: 20,
                      color: canSend
                          ? colors.onPrimary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
