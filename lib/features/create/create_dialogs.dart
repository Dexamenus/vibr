part of 'create_screen.dart';

enum _PublishAction { postNow, schedule }

class _CaptionPromptDialog extends StatefulWidget {
  const _CaptionPromptDialog();

  @override
  State<_CaptionPromptDialog> createState() => _CaptionPromptDialogState();
}

class _CaptionPromptDialogState extends State<_CaptionPromptDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final prompt = _controller.text.trim();
    if (prompt.isEmpty) {
      setState(
        () => _error = VibrLocalizations.text(
          context,
          'Masukkan topik atau ide untuk melanjutkan.',
        ),
      );
      return;
    }
    Navigator.of(context).pop(prompt);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      backgroundColor: theme.colorScheme.surfaceContainerHighest,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              VibrLocalizations.text(context, 'Jelaskan ide caption'),
              style: TextStyle(
                color: theme.colorScheme.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              VibrLocalizations.text(
                context,
                'Caption ini ingin membahas apa?',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('caption-prompt-field'),
              controller: _controller,
              autofocus: true,
              minLines: 3,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              style: theme.textTheme.bodyLarge?.copyWith(fontSize: 13),
              decoration: InputDecoration(
                hintText: VibrLocalizations.text(
                  context,
                  'Contoh: koleksi musim semi terbaru',
                ),
                errorText: _error,
                filled: true,
                fillColor: theme.colorScheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: theme.dividerColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: theme.dividerColor),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(VibrLocalizations.text(context, 'Batal')),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const ValueKey('generate-from-prompt'),
                  onPressed: _submit,
                  child: Text(VibrLocalizations.text(context, 'Buat')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PublishOptionsDialog extends StatelessWidget {
  const _PublishOptionsDialog();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      backgroundColor: theme.colorScheme.surfaceContainerHighest,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    VibrLocalizations.text(
                      context,
                      'Terbitkan sekarang atau jadwalkan?',
                    ),
                    style: TextStyle(
                      color: theme.colorScheme.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  tooltip: VibrLocalizations.text(context, 'Tutup'),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.cancel_outlined, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 4),
            PrimaryButton(
              label: VibrLocalizations.text(context, 'Terbitkan sekarang'),
              showIcon: false,
              onPressed: () => Navigator.pop(context, _PublishAction.postNow),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton(
                onPressed: () =>
                    Navigator.pop(context, _PublishAction.schedule),
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.onSurface,
                  side: BorderSide(color: theme.dividerColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(VibrLocalizations.text(context, 'Jadwalkan')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
