import 'package:flutter/material.dart';

/// Date of birth picked with three dropdowns: Day, Month and Year.
///
/// [onChanged] receives the full date once all three are chosen, otherwise null.
/// Days that don't exist in the chosen month (31 June, 29 Feb in a common year)
/// are left out, and a day that stops being valid is cleared.
class DateOfBirthDropdowns extends StatefulWidget {
  const DateOfBirthDropdowns({
    super.key,
    required this.onChanged,
    this.initialValue,
    this.firstYear,
    this.lastYear,
    this.label = 'Date of birth',
    this.helperText,
    this.errorText,
    this.enabled = true,
  });

  final ValueChanged<DateTime?> onChanged;
  final DateTime? initialValue;

  /// Oldest year offered. Defaults to 36 years ago.
  final int? firstYear;

  /// Newest year offered. Defaults to 13 years ago.
  final int? lastYear;
  final String label;
  final String? helperText;
  final String? errorText;
  final bool enabled;

  @override
  State<DateOfBirthDropdowns> createState() => _DateOfBirthDropdownsState();
}

class _DateOfBirthDropdownsState extends State<DateOfBirthDropdowns> {
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  int? _day;
  int? _month;
  int? _year;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialValue;
    if (initial != null) {
      _day = initial.day;
      _month = initial.month;
      _year = initial.year;
    }
  }

  int get _firstYear => widget.firstYear ?? DateTime.now().year - 36;
  int get _lastYear => widget.lastYear ?? DateTime.now().year - 13;

  int _daysIn(int? month, int? year) {
    if (month == null) return 31;
    // Day 0 of the next month is the last day of this one. A leap year stands in until a year is chosen.
    return DateTime(year ?? 2000, month + 1, 0).day;
  }

  void _update({int? day, int? month, int? year}) {
    setState(() {
      _day = day ?? _day;
      _month = month ?? _month;
      _year = year ?? _year;
      if (_day != null && _day! > _daysIn(_month, _year)) _day = null;
    });
    final complete = _day != null && _month != null && _year != null;
    widget.onChanged(complete ? DateTime(_year!, _month!, _day!) : null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasError = widget.errorText != null;
    final years = [
      for (var y = _lastYear; y >= _firstYear; y--) y,
      // Keep an out-of-range saved year selectable so the field still shows it.
      if (_year != null && (_year! > _lastYear || _year! < _firstYear)) _year!,
    ];
    final maxDay = _daysIn(_month, _year);

    InputDecoration decoration(String label) => InputDecoration(
          labelText: label,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          // An empty error text turns the border red without repeating the message on each box.
          errorText: hasError ? '' : null,
          errorStyle: const TextStyle(height: 0, fontSize: 0),
        );

    Widget dropdown<T>({
      required String label,
      required T? value,
      required List<DropdownMenuItem<T>> items,
      required ValueChanged<T?> onChanged,
    }) {
      return Expanded(
        child: DropdownButtonFormField<T>(
          key: ValueKey('$label-$value-${items.length}'),
          initialValue: value,
          isExpanded: true,
          decoration: decoration(label),
          items: items,
          onChanged: widget.enabled ? onChanged : null,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Row(
            children: [
              Icon(Icons.cake_outlined, size: 18, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Text(widget.label, style: theme.textTheme.labelLarge),
            ],
          ),
        ),
        Row(
          children: [
            dropdown<int>(
              label: 'Day',
              value: _day,
              items: [
                for (var d = 1; d <= maxDay; d++)
                  DropdownMenuItem(value: d, child: Text('$d')),
              ],
              onChanged: (v) => _update(day: v),
            ),
            const SizedBox(width: 8),
            dropdown<int>(
              label: 'Month',
              value: _month,
              items: [
                for (var m = 1; m <= 12; m++)
                  DropdownMenuItem(value: m, child: Text(_months[m - 1])),
              ],
              onChanged: (v) => _update(month: v),
            ),
            const SizedBox(width: 8),
            dropdown<int>(
              label: 'Year',
              value: _year,
              items: [
                for (final y in years)
                  DropdownMenuItem(value: y, child: Text('$y')),
              ],
              onChanged: (v) => _update(year: v),
            ),
          ],
        ),
        if (hasError || widget.helperText != null)
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 6),
            child: Text(
              widget.errorText ?? widget.helperText!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: hasError ? theme.colorScheme.error : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}
