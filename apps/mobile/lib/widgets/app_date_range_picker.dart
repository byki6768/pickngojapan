import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_tokens.dart';

/// Material-like compact calendar width (day cells ~40dp).
const double _kCalendarMaxWidth = 384;

/// Opens a fullscreen date-range picker with a light-orange pill **Save** button
/// and a compact vertically scrolling calendar (Material-sized, not full-bleed).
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
  late final List<DateTime> _months;
  final GlobalKey _initialMonthKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _start = widget.initialDateRange?.start;
    _end = widget.initialDateRange?.end;
    _months = _buildMonthList(widget.firstDate, widget.lastDate);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _initialMonthKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, alignment: 0.05);
      }
    });
  }

  List<DateTime> _buildMonthList(DateTime first, DateTime last) {
    final months = <DateTime>[];
    var cursor = DateTime(first.year, first.month);
    final end = DateTime(last.year, last.month);
    while (!cursor.isAfter(end)) {
      months.add(cursor);
      cursor = DateTime(cursor.year, cursor.month + 1);
    }
    return months;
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

  void _save() {
    if (!_canSave) return;
    Navigator.of(context).pop(DateTimeRange(start: _start!, end: _end!));
  }

  int get _initialMonthIndex {
    final anchor = _start ?? widget.firstDate;
    final i = _months.indexWhere(
      (m) => m.year == anchor.year && m.month == anchor.month,
    );
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context) {
    final headline = '${_formatDay(_start)} – ${_formatDay(_end)}';
    final initialIndex = _initialMonthIndex;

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
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _kCalendarMaxWidth),
          child: Column(
            children: [
              const _WeekdayRow(),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: _months.length,
                  itemBuilder: (context, index) {
                    return _MonthBlock(
                      key: index == initialIndex ? _initialMonthKey : null,
                      month: _months[index],
                      firstDate: widget.firstDate,
                      lastDate: widget.lastDate,
                      start: _start,
                      end: _end,
                      onDayTap: _onDayTap,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeekdayRow extends StatelessWidget {
  const _WeekdayRow();

  static const _labels = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(
        children: [
          for (final label in _labels)
            Expanded(
              child: SizedBox(
                height: 32,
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
            ),
        ],
      ),
    );
  }
}

class _MonthBlock extends StatelessWidget {
  const _MonthBlock({
    super.key,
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
    final rowCount = (itemCount + 6) ~/ 7;

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              DateFormat.yMMMM().format(month),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppTokens.ink,
                  ),
            ),
          ),
          for (var row = 0; row < rowCount; row++)
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  for (var col = 0; col < 7; col++)
                    Expanded(
                      child: _dayCell(
                        index: row * 7 + col,
                        firstWeekday: firstWeekday,
                        daysInMonth: daysInMonth,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _dayCell({
    required int index,
    required int firstWeekday,
    required int daysInMonth,
  }) {
    if (index < firstWeekday) return const SizedBox.shrink();
    final dayNum = index - firstWeekday + 1;
    if (dayNum > daysInMonth) return const SizedBox.shrink();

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
            shape: BoxShape.circle,
          ),
          child: Text(
            '$dayNum',
            style: TextStyle(
              color: textColor,
              fontWeight: endpoint ? FontWeight.w700 : FontWeight.w500,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}
