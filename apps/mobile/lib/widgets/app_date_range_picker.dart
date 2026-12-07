import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_tokens.dart';

/// Opens a fullscreen date-range picker with a light-orange pill **Save** button.
///
/// Flutter's stock [showDateRangePicker] hard-codes Save as a plain [TextButton]
/// (ignores [DatePickerThemeData.confirmButtonStyle]), so this uses a custom
/// chrome while keeping teal selection colors for the calendar.
Future<DateTimeRange?> showAppDateRangePicker({
  required BuildContext context,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTimeRange? initialDateRange,
  String? helpText,
  String? cancelText,
  String? confirmText,
  String? saveText,
  Locale? locale,
}) {
  final normalizedFirst = DateUtils.dateOnly(firstDate);
  final normalizedLast = DateUtils.dateOnly(lastDate);
  assert(!normalizedLast.isBefore(normalizedFirst));

  return Navigator.of(context).push<DateTimeRange>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (context) {
        Widget page = _AppDateRangePickerPage(
          firstDate: normalizedFirst,
          lastDate: normalizedLast,
          initialDateRange: initialDateRange == null
              ? null
              : DateTimeRange(
                  start: DateUtils.dateOnly(initialDateRange.start),
                  end: DateUtils.dateOnly(initialDateRange.end),
                ),
          helpText: helpText,
          saveText: saveText ?? confirmText,
        );
        if (locale != null) {
          page = Localizations.override(
            context: context,
            locale: locale,
            child: page,
          );
        }
        return page;
      },
    ),
  );
}

class _AppDateRangePickerPage extends StatefulWidget {
  const _AppDateRangePickerPage({
    required this.firstDate,
    required this.lastDate,
    required this.initialDateRange,
    this.helpText,
    this.saveText,
  });

  final DateTime firstDate;
  final DateTime lastDate;
  final DateTimeRange? initialDateRange;
  final String? helpText;
  final String? saveText;

  @override
  State<_AppDateRangePickerPage> createState() =>
      _AppDateRangePickerPageState();
}

class _AppDateRangePickerPageState extends State<_AppDateRangePickerPage> {
  DateTime? _start;
  DateTime? _end;
  late DateTime _visibleMonth;

  @override
  void initState() {
    super.initState();
    _start = widget.initialDateRange?.start;
    _end = widget.initialDateRange?.end;
    _visibleMonth = DateTime(
      (_start ?? widget.firstDate).year,
      (_start ?? widget.firstDate).month,
    );
  }

  bool get _canSave => _start != null && _end != null;

  String get _helpLabel {
    if (widget.helpText != null) return widget.helpText!;
    return MaterialLocalizations.of(context).dateRangePickerHelpText;
  }

  String get _saveLabel {
    if (widget.saveText != null) return widget.saveText!;
    return MaterialLocalizations.of(context).saveButtonLabel;
  }

  String _formatDay(DateTime? date) {
    if (date == null) return '—';
    return DateFormat.MMMd().format(date);
  }

  void _onDayTap(DateTime day) {
    final date = DateUtils.dateOnly(day);
    if (date.isBefore(widget.firstDate) || date.isAfter(widget.lastDate)) {
      return;
    }

    setState(() {
      if (_start == null || (_start != null && _end != null)) {
        _start = date;
        _end = null;
        return;
      }
      if (date.isBefore(_start!)) {
        _end = _start;
        _start = date;
      } else {
        _end = date;
      }
    });
  }

  void _shiftMonth(int delta) {
    final next = DateTime(_visibleMonth.year, _visibleMonth.month + delta);
    final firstMonth = DateTime(widget.firstDate.year, widget.firstDate.month);
    final lastMonth = DateTime(widget.lastDate.year, widget.lastDate.month);
    if (next.isBefore(firstMonth) || next.isAfter(lastMonth)) return;
    setState(() => _visibleMonth = next);
  }

  void _save() {
    if (!_canSave) return;
    Navigator.of(context).pop(
      DateTimeRange(start: _start!, end: _end!),
    );
  }

  @override
  Widget build(BuildContext context) {
    final headline = '${_formatDay(_start)} – ${_formatDay(_end)}';

    return Scaffold(
      backgroundColor: AppTokens.surface,
      appBar: AppBar(
        backgroundColor: AppTokens.surface,
        foregroundColor: AppTokens.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: CloseButton(onPressed: () => Navigator.of(context).pop()),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _canSave ? _save : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppTokens.lodgingMarker,
                foregroundColor: AppTokens.ink,
                disabledBackgroundColor:
                    AppTokens.lodgingMarker.withValues(alpha: 0.35),
                disabledForegroundColor: AppTokens.ink.withValues(alpha: 0.45),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                minimumSize: const Size(64, 40),
                shape: const StadiumBorder(
                  side: BorderSide(color: AppTokens.ink, width: 1.2),
                ),
                textStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              child: Text(_saveLabel),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(72),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(72, 0, 16, 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _helpLabel,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppTokens.muted,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    headline,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: AppTokens.ink,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          _MonthHeader(
            month: _visibleMonth,
            onPrev: () => _shiftMonth(-1),
            onNext: () => _shiftMonth(1),
          ),
          Expanded(
            child: _MonthGrid(
              month: _visibleMonth,
              firstDate: widget.firstDate,
              lastDate: widget.lastDate,
              start: _start,
              end: _end,
              onDayTap: _onDayTap,
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.onPrev,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            onPressed: onPrev,
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Text(
              DateFormat.yMMMM().format(month),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppTokens.ink,
                  ),
            ),
          ),
          IconButton(
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.firstDate,
    required this.lastDate,
    required this.start,
    required this.end,
    required this.onDayTap,
  });

  final DateTime month;
  final DateTime firstDate;
  final DateTime lastDate;
  final DateTime? start;
  final DateTime? end;
  final ValueChanged<DateTime> onDayTap;

  static const _weekdayLabels = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

  bool _inRange(DateTime day) {
    if (start == null || end == null) return false;
    return !day.isBefore(start!) && !day.isAfter(end!);
  }

  bool _isEndpoint(DateTime day) {
    return (start != null && DateUtils.isSameDay(day, start!)) ||
        (end != null && DateUtils.isSameDay(day, end!));
  }

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final firstWeekday = DateTime(month.year, month.month, 1).weekday % 7;
    final itemCount = firstWeekday + daysInMonth;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (final label in _weekdayLabels)
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppTokens.muted,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
            ),
            itemCount: itemCount,
            itemBuilder: (context, index) {
              if (index < firstWeekday) {
                return const SizedBox.shrink();
              }
              final dayNum = index - firstWeekday + 1;
              final day = DateTime(month.year, month.month, dayNum);
              final enabled = !day.isBefore(firstDate) && !day.isAfter(lastDate);
              final endpoint = _isEndpoint(day);
              final inRange = _inRange(day);

              final Color? fill = endpoint
                  ? AppTokens.primary
                  : inRange
                      ? AppTokens.primary.withValues(alpha: 0.16)
                      : null;
              final Color textColor = !enabled
                  ? AppTokens.muted.withValues(alpha: 0.35)
                  : endpoint
                      ? Colors.white
                      : AppTokens.ink;

              return InkWell(
                onTap: enabled ? () => onDayTap(day) : null,
                customBorder: const CircleBorder(),
                child: Center(
                  child: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: fill,
                      shape: endpoint || inRange
                          ? (endpoint ? BoxShape.circle : BoxShape.rectangle)
                          : BoxShape.circle,
                      borderRadius:
                          inRange && !endpoint ? BorderRadius.circular(20) : null,
                    ),
                    child: Text(
                      '$dayNum',
                      style: TextStyle(
                        color: textColor,
                        fontWeight:
                            endpoint ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
