import 'package:flutter/material.dart';

import '../../core/localization/vibr_localizations.dart';
import 'chat_repository.dart';
import 'chatbot_avatar.dart';

/// Panel kiri halaman chat: tombol percakapan baru dan daftar riwayat.
class ChatSidebar extends StatelessWidget {
  const ChatSidebar({
    super.key,
    required this.conversations,
    required this.hasError,
    required this.selectedId,
    required this.onNewChat,
    required this.onSelected,
    required this.onRetry,
  });

  /// null = belum selesai dimuat.
  final List<ChatConversation>? conversations;
  final bool hasError;
  final String? selectedId;
  final VoidCallback onNewChat;
  final ValueChanged<ChatConversation> onSelected;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final t = (String value) => VibrLocalizations.text(context, value);

    return Material(
      color: colors.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              child: Row(
                children: [
                  const ChatbotAvatar(size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      t('Asisten AI Vibr'),
                      style: theme.textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: OutlinedButton.icon(
                key: const ValueKey('chatbot-new'),
                onPressed: onNewChat,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text(t('Chat baru')),
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  minimumSize: const Size.fromHeight(46),
                  foregroundColor: colors.onSurface,
                  side: BorderSide(color: theme.dividerColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _buildList(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final t = (String value) => VibrLocalizations.text(context, value);
    final items = conversations;

    if (items == null || items.isEmpty) {
      return Center(
        child: hasError
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t('Riwayat gagal dimuat.'),
                    style: theme.textTheme.bodyMedium,
                  ),
                  TextButton(onPressed: onRetry, child: Text(t('Coba lagi'))),
                ],
              )
            : items == null
            ? const CircularProgressIndicator()
            : Text(
                t('Belum ada percakapan.'),
                style: theme.textTheme.bodyMedium,
              ),
      );
    }

    final now = DateTime.now();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final group = chatDateGroup(item.updatedAt, now);
        final isFirst =
            index == 0 ||
            chatDateGroup(items[index - 1].updatedAt, now) != group;
        final selected = item.id == selectedId;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isFirst)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
                child: Text(
                  t(group).toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            Semantics(
              selected: selected,
              button: true,
              child: Material(
                color: selected
                    ? colors.primary.withValues(alpha: 0.16)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onSelected(item),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurface,
                        fontWeight: selected ? FontWeight.w600 : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

String chatDateGroup(DateTime date, DateTime now) {
  // UTC supaya selisih hari tidak meleset karena pergantian jam musim panas.
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(date.year, date.month, date.day)).inDays;
  if (days <= 0) return 'Hari ini';
  if (days == 1) return 'Kemarin';
  if (days <= 7) return '7 hari terakhir';
  return 'Lebih lama';
}
