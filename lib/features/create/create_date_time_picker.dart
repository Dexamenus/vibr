part of 'create_screen.dart';

class _DateTimePickerDialog extends StatefulWidget {
  const _DateTimePickerDialog({
    required this.initialDateTime,
    this.title,
    this.confirmLabel,
    this.nowProvider,
  });

  final DateTime initialDateTime;
  final String? title;
  final String? confirmLabel;
  final DateTime Function()? nowProvider;

  @override
  State<_DateTimePickerDialog> createState() => _DateTimePickerDialogState();
}

class _DateTimePickerDialogState extends State<_DateTimePickerDialog> {
  late DateTime _selectedDate;
  late DateTime _displayedMonth;
  late int _hour;
  late int _minute;
  late final TextEditingController _hourController;
  late final TextEditingController _minuteController;
  late final FocusNode _hourFocusNode;
  late final FocusNode _minuteFocusNode;
  String? _validationError;

  DateTime get _now => (widget.nowProvider ?? DateTime.now)();

  /// Waktu paling awal yang diizinkan (menit berikutnya setelah waktu saat ini).
  DateTime get _minDateTime {
    final now = _now;
    return DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
    ).add(const Duration(minutes: 1));
  }

  DateTime get _minDateOnly => DateUtils.dateOnly(_minDateTime);
  int get _maximumYear => _minDateTime.year + 5;

  @override
  void initState() {
    super.initState();
    final minAllowed = _minDateTime;
    final initial = widget.initialDateTime.isBefore(minAllowed)
        ? minAllowed
        : widget.initialDateTime;
    _selectedDate = DateUtils.dateOnly(initial);
    _displayedMonth = DateTime(initial.year, initial.month);
    _hour = initial.hour;
    _minute = initial.minute;
    _hourController = TextEditingController(
      text: _hour.toString().padLeft(2, '0'),
    );
    _minuteController = TextEditingController(
      text: _minute.toString().padLeft(2, '0'),
    );
    _hourFocusNode = FocusNode()..addListener(_onHourFocusChanged);
    _minuteFocusNode = FocusNode()..addListener(_onMinuteFocusChanged);
  }

  @override
  void dispose() {
    _hourFocusNode.removeListener(_onHourFocusChanged);
    _minuteFocusNode.removeListener(_onMinuteFocusChanged);
    _hourFocusNode.dispose();
    _minuteFocusNode.dispose();
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  void _onHourFocusChanged() {
    if (!_hourFocusNode.hasFocus) {
      final parsed = int.tryParse(_hourController.text.trim());
      if (parsed != null && parsed >= 0 && parsed <= 23) {
        _setControllerText(_hourController, parsed.toString().padLeft(2, '0'));
      }
    }
  }

  void _onMinuteFocusChanged() {
    if (!_minuteFocusNode.hasFocus) {
      final parsed = int.tryParse(_minuteController.text.trim());
      if (parsed != null && parsed >= 0 && parsed <= 59) {
        _setControllerText(_minuteController, parsed.toString().padLeft(2, '0'));
      }
    }
  }

  void _setControllerText(TextEditingController controller, String text) {
    if (controller.text == text) return;
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _syncTimeControllers() {
    _setControllerText(_hourController, _hour.toString().padLeft(2, '0'));
    _setControllerText(_minuteController, _minute.toString().padLeft(2, '0'));
  }

  bool get _isMinDateSelected =>
      DateUtils.isSameDay(_selectedDate, _minDateOnly);

  void _clampSelectedTimeToMinIfNeeded() {
    final minAllowed = _minDateTime;
    if (_selectedDate.isBefore(_minDateOnly)) {
      _selectedDate = _minDateOnly;
    }
    if (_selectedDateTime.isBefore(minAllowed)) {
      _hour = minAllowed.hour;
      _minute = minAllowed.minute;
      _syncTimeControllers();
    }
    _validationError = null;
  }

  List<DateTime> get _days {
    final firstOfMonth = DateTime(_displayedMonth.year, _displayedMonth.month);
    final offset = firstOfMonth.weekday % 7;
    final numberOfDays = DateTime(
      _displayedMonth.year,
      _displayedMonth.month + 1,
      0,
    ).day;
    final rowCount = ((numberOfDays + offset) / 7).ceil();
    final firstDay = firstOfMonth.subtract(Duration(days: offset));
    return List.generate(
      rowCount * 7,
      (index) => firstDay.add(Duration(days: index)),
    );
  }

  bool get _canGoToPreviousMonth {
    final firstAllowed = DateTime(_minDateOnly.year, _minDateOnly.month);
    return DateTime(
          _displayedMonth.year,
          _displayedMonth.month - 1,
        ).compareTo(firstAllowed) >=
        0;
  }

  bool get _canGoToNextMonth =>
      _displayedMonth.year < _maximumYear ||
      (_displayedMonth.year == _maximumYear && _displayedMonth.month < 12);

  void _changeMonth(int delta) {
    if ((delta < 0 && !_canGoToPreviousMonth) ||
        (delta > 0 && !_canGoToNextMonth)) {
      return;
    }
    final nextMonth = DateTime(
      _displayedMonth.year,
      _displayedMonth.month + delta,
    );
    setState(() {
      _displayedMonth = nextMonth;
      final lastDay = DateTime(nextMonth.year, nextMonth.month + 1, 0).day;
      final day = _selectedDate.day.clamp(1, lastDay);
      _selectedDate = DateTime(nextMonth.year, nextMonth.month, day);
      _clampSelectedTimeToMinIfNeeded();
    });
  }

  void _changeYear(int delta) {
    final year = _displayedMonth.year + delta;
    if (year < _minDateOnly.year || year > _maximumYear) return;
    setState(() {
      _displayedMonth = DateTime(year, _displayedMonth.month);
      final lastDay = DateTime(year, _displayedMonth.month + 1, 0).day;
      final day = _selectedDate.day.clamp(1, lastDay);
      _selectedDate = DateTime(year, _displayedMonth.month, day);
      _clampSelectedTimeToMinIfNeeded();
    });
  }

  bool get _canIncrementHour {
    if (_isMinDateSelected) return _hour < 23;
    return true;
  }

  bool get _canDecrementHour {
    if (_isMinDateSelected) {
      return _hour > _minDateTime.hour;
    }
    return true;
  }

  bool get _canIncrementMinute {
    if (_isMinDateSelected) {
      return !(_hour == 23 && _minute == 59);
    }
    return true;
  }

  bool get _canDecrementMinute {
    if (_isMinDateSelected) {
      final candidate = _selectedDateTime.subtract(const Duration(minutes: 1));
      return !candidate.isBefore(_minDateTime);
    }
    return true;
  }

  void _changeHour(int delta) {
    final minAllowed = _minDateTime;
    setState(() {
      if (_isMinDateSelected) {
        final nextHour = _hour + delta;
        if (nextHour < minAllowed.hour || nextHour > 23) {
          _validationError = 'Waktu tidak boleh sebelum waktu saat ini.';
          return;
        }
        _hour = nextHour;
        if (_hour == minAllowed.hour && _minute < minAllowed.minute) {
          _minute = minAllowed.minute;
        }
      } else {
        _hour = (_hour + delta) % 24;
        if (_hour < 0) _hour += 24;
      }
      _validationError = null;
      _syncTimeControllers();
    });
  }

  void _changeMinute(int delta) {
    final minAllowed = _minDateTime;
    setState(() {
      if (_isMinDateSelected) {
        final candidate = _selectedDateTime.add(Duration(minutes: delta));
        if (candidate.isBefore(minAllowed) ||
            !DateUtils.isSameDay(candidate, _selectedDate)) {
          if (candidate.isBefore(minAllowed)) {
            _validationError = 'Waktu tidak boleh sebelum waktu saat ini.';
          }
          return;
        }
        _hour = candidate.hour;
        _minute = candidate.minute;
      } else {
        _minute = (_minute + delta) % 60;
        if (_minute < 0) _minute += 60;
      }
      _validationError = null;
      _syncTimeControllers();
    });
  }

  void _onManualTimeChanged() {
    final hourText = _hourController.text.trim();
    final minuteText = _minuteController.text.trim();
    final parsedHour = int.tryParse(hourText);
    final parsedMinute = int.tryParse(minuteText);

    setState(() {
      if (hourText.isEmpty || minuteText.isEmpty) {
        _validationError = 'Masukkan jam (00-23) dan menit (00-59).';
        return;
      }
      if (parsedHour == null || parsedHour < 0 || parsedHour > 23) {
        _validationError = 'Jam harus antara 00 dan 23.';
        return;
      }
      if (parsedMinute == null || parsedMinute < 0 || parsedMinute > 59) {
        _validationError = 'Menit harus antara 00 dan 59.';
        return;
      }

      _hour = parsedHour;
      _minute = parsedMinute;

      if (_selectedDateTime.isBefore(_minDateTime)) {
        _validationError = 'Waktu tidak boleh sebelum waktu saat ini.';
      } else {
        _validationError = null;
      }
    });
  }

  DateTime get _selectedDateTime => DateTime(
    _selectedDate.year,
    _selectedDate.month,
    _selectedDate.day,
    _hour,
    _minute,
  );

  void _confirm() {
    final hourText = _hourController.text.trim();
    final minuteText = _minuteController.text.trim();
    final parsedHour = int.tryParse(hourText);
    final parsedMinute = int.tryParse(minuteText);

    if (parsedHour == null || parsedHour < 0 || parsedHour > 23) {
      setState(() => _validationError = 'Jam harus antara 00 dan 23.');
      return;
    }
    if (parsedMinute == null || parsedMinute < 0 || parsedMinute > 59) {
      setState(() => _validationError = 'Menit harus antara 00 dan 59.');
      return;
    }

    _hour = parsedHour;
    _minute = parsedMinute;
    final candidate = _selectedDateTime;
    if (candidate.isBefore(_minDateTime)) {
      setState(
        () => _validationError = 'Waktu tidak boleh sebelum waktu saat ini.',
      );
      return;
    }

    Navigator.pop(context, candidate);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      backgroundColor: theme.colorScheme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          VibrLocalizations.text(
                            context,
                            widget.title ?? 'Tanggal & waktu',
                          ),
                          style: TextStyle(
                            color: theme.colorScheme.onSurface,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatTimeZoneLabel(_selectedDateTime),
                          key: const ValueKey('picker-timezone-label'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: VibrLocalizations.text(context, 'Tutup'),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: _buildDatePicker()),
                  Container(
                    width: 1,
                    height: 250,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: theme.dividerColor,
                  ),
                  Expanded(flex: 5, child: _buildTimePicker()),
                ],
              ),
              if (_validationError != null) ...[
                const SizedBox(height: 8),
                Container(
                  key: const ValueKey('date-time-error'),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.red.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 16,
                        color: AppColors.red,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          VibrLocalizations.text(context, _validationError!),
                          style: const TextStyle(
                            color: AppColors.red,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(VibrLocalizations.text(context, 'Batal')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PrimaryButton(
                      key: const ValueKey('confirm-date-time'),
                      label: VibrLocalizations.text(
                        context,
                        widget.confirmLabel ?? 'Selesai',
                      ),
                      onPressed: _confirm,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDatePicker() {
    final colorScheme = Theme.of(context).colorScheme;
    const weekdays = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];
    final days = _days;
    final isCurrentYear = _displayedMonth.year == _minDateOnly.year;
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            VibrLocalizations.text(context, 'Tanggal'),
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Row(
          children: [
            IconButton(
              onPressed: _canGoToPreviousMonth ? () => _changeMonth(-1) : null,
              tooltip: VibrLocalizations.text(context, 'Bulan sebelumnya'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_left_rounded, size: 18),
            ),
            Expanded(
              child: Text(
                DateFormat(
                  'MMM',
                  Localizations.localeOf(context).toString(),
                ).format(_displayedMonth),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              onPressed: _canGoToNextMonth ? () => _changeMonth(1) : null,
              tooltip: VibrLocalizations.text(context, 'Bulan berikutnya'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_right_rounded, size: 18),
            ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              onPressed: isCurrentYear ? null : () => _changeYear(-1),
              tooltip: VibrLocalizations.text(context, 'Tahun sebelumnya'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.remove_rounded, size: 15),
            ),
            Text(
              '${_displayedMonth.year}',
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            IconButton(
              onPressed: _displayedMonth.year >= _maximumYear
                  ? null
                  : () => _changeYear(1),
              tooltip: VibrLocalizations.text(context, 'Tahun berikutnya'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.add_rounded, size: 15),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (final weekday in weekdays)
              Expanded(
                child: Center(
                  child: Text(
                    VibrLocalizations.text(context, weekday),
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 9,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 3),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: days.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisExtent: 27,
          ),
          itemBuilder: (context, index) {
            final day = days[index];
            final disabled =
                day.isBefore(_minDateOnly) ||
                day.year > _maximumYear ||
                day.month != _displayedMonth.month;
            final selected = DateUtils.isSameDay(day, _selectedDate);
            return Center(
              child: InkWell(
                onTap: disabled
                    ? null
                    : () => setState(() {
                        _selectedDate = day;
                        _clampSelectedTimeToMinIfNeeded();
                      }),
                customBorder: const CircleBorder(),
                child: Container(
                  width: 25,
                  height: 25,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? colorScheme.primary : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${day.day}',
                    style: TextStyle(
                      color: selected
                          ? colorScheme.onPrimary
                          : disabled
                          ? colorScheme.onSurfaceVariant.withValues(alpha: 0.4)
                          : colorScheme.onSurface,
                      fontSize: 10,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildTimePicker() {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        const SizedBox(height: 12),
        Text(
          VibrLocalizations.text(context, 'Waktu'),
          style: TextStyle(
            color: colorScheme.onSurface,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          VibrLocalizations.text(context, 'Ketik atau pakai panah'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontSize: 9.5,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _TimeColumn(
              fieldKey: const ValueKey('hour-input-field'),
              incrementKey: const ValueKey('hour-increment'),
              decrementKey: const ValueKey('hour-decrement'),
              controller: _hourController,
              focusNode: _hourFocusNode,
              onChanged: (_) => _onManualTimeChanged(),
              onIncrement: _canIncrementHour ? () => _changeHour(1) : null,
              onDecrement: _canDecrementHour ? () => _changeHour(-1) : null,
              tooltip: VibrLocalizations.text(context, 'Jam'),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                ':',
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            _TimeColumn(
              fieldKey: const ValueKey('minute-input-field'),
              incrementKey: const ValueKey('minute-increment'),
              decrementKey: const ValueKey('minute-decrement'),
              controller: _minuteController,
              focusNode: _minuteFocusNode,
              onChanged: (_) => _onManualTimeChanged(),
              onIncrement: _canIncrementMinute ? () => _changeMinute(1) : null,
              onDecrement: _canDecrementMinute ? () => _changeMinute(-1) : null,
              tooltip: VibrLocalizations.text(context, 'Menit'),
            ),
          ],
        ),
      ],
    );
  }
}

class _TimeColumn extends StatelessWidget {
  const _TimeColumn({
    required this.fieldKey,
    required this.incrementKey,
    required this.decrementKey,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onIncrement,
    required this.onDecrement,
    required this.tooltip,
  });

  final Key fieldKey;
  final Key incrementKey;
  final Key decrementKey;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: incrementKey,
          onPressed: onIncrement,
          tooltip: '${VibrLocalizations.text(context, 'Tambah')} $tooltip',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 18),
        ),
        SizedBox(
          width: 44,
          child: TextField(
            key: fieldKey,
            controller: controller,
            focusNode: focusNode,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(2),
            ],
            onChanged: onChanged,
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 8,
                horizontal: 4,
              ),
              filled: true,
              fillColor: colorScheme.surfaceContainerHighest,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppColors.accent, width: 1.4),
              ),
            ),
          ),
        ),
        IconButton(
          key: decrementKey,
          onPressed: onDecrement,
          tooltip: '${VibrLocalizations.text(context, 'Kurangi')} $tooltip',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
        ),
      ],
    );
  }
}
