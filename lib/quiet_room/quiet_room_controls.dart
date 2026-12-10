// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The shared Quiet Room controls (plan 2026-12-09 starter tree, Task 5, End state 6). The goal
// screens drew stock Material controls: the theme's bright blue on a filled button, a blue text
// link and the stock date picker. These controls draw from the Quiet Room tokens
// (lib/flutter_flow/quiet_room.dart) instead, in Daylight and in Nightfall:
//   * [QrPrimaryButton]: the one loud action on a screen (Save, Next). It fills with the hero
//     pair ([QuietRoomTokens.heroFill] and [QuietRoomTokens.heroInk]), which holds its contrast
//     in both palettes, where brand700 with onBrand vanishes in Nightfall;
//   * [QrSecondaryButton]: a plain action (Back, "Set a big goal"). Ink on the surface, with a
//     control border;
//   * [QrQuietLink]: a quiet text link ("Pause or drop", "Study record"). Muted ink, underlined,
//     never blue;
//   * [QrHeading]: a screen title in the Quiet Room title face, marked as a heading for a
//     screen reader;
//   * [showQrDayPicker] and [QrDayPicker]: a month of days in place of `showDatePicker`. One tap
//     on a day picks it and closes. A day outside the range takes no tap.
// Every button and link is at least [QuietRoomMetrics.targetMin] tall. A day cell is 44 px tall.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart'
    show qrText, qrTitle;
import '/components/pages/quiet_room_mastery/local_day.dart';
import '/flutter_flow/quiet_room.dart';

RoundedRectangleBorder _shape() => RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusSm));

/// The one loud action on a screen. A null [onPressed] turns it off.
class QrPrimaryButton extends StatelessWidget {
  const QrPrimaryButton({super.key, required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: t.heroFill,
        foregroundColor: t.heroInk,
        disabledBackgroundColor: t.canvasSunken,
        disabledForegroundColor: t.inkMuted,
        minimumSize: const Size(0, QuietRoomMetrics.targetMin),
        padding:
            const EdgeInsets.symmetric(horizontal: QuietRoomMetrics.space24),
        shape: _shape(),
        elevation: 0,
        textStyle: qrText(t, size: 15, weight: FontWeight.w600),
      ),
      child: Text(label),
    );
  }
}

/// A plain action: ink on the surface, with a control border.
class QrSecondaryButton extends StatelessWidget {
  const QrSecondaryButton({super.key, required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: t.ink,
        backgroundColor: t.surface,
        disabledForegroundColor: t.inkSubtle,
        side: BorderSide(
            color: t.borderControl, width: QuietRoomMetrics.strokeControl),
        minimumSize: const Size(0, QuietRoomMetrics.targetMin),
        padding:
            const EdgeInsets.symmetric(horizontal: QuietRoomMetrics.space16),
        shape: _shape(),
        textStyle: qrText(t, size: 15, weight: FontWeight.w600),
      ),
      child: Text(label),
    );
  }
}

/// A quiet text link: muted ink, underlined, never the theme's blue.
class QrQuietLink extends StatelessWidget {
  const QrQuietLink({super.key, required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: t.inkMuted,
        disabledForegroundColor: t.inkSubtle,
        minimumSize: const Size(0, QuietRoomMetrics.targetMin),
        padding:
            const EdgeInsets.symmetric(horizontal: QuietRoomMetrics.space8),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusXs)),
        // The style rides textStyle, not the Text, so the button resolves the colour from
        // foregroundColor or disabledForegroundColor. An explicit Text colour would win over both.
        textStyle: qrText(t, size: 14, weight: FontWeight.w600).copyWith(
          decoration: TextDecoration.underline,
          decorationColor: t.borderControl,
        ),
      ),
      child: Text(label),
    );
  }
}

/// A screen title in the Quiet Room title face, marked as a heading.
class QrHeading extends StatelessWidget {
  const QrHeading(this.text, {super.key, this.size = 28});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child:
            Text(text, style: qrTitle(QuietRoomTokens.of(context), size: size)),
      );
}

/// The local day of the calendar date [y]-[m]-[d]. A day past the month's end rolls over.
int _dayOf(int y, int m, int d) =>
    DateTime.utc(y, m, d).difference(kLocalDayEpoch).inDays;

/// Opens the Quiet Room day picker over the screen. Returns the picked local day, or null when
/// the learner closes it with no day. [initial] outside [first] to [last] opens on the nearest
/// end of the range.
Future<int?> showQrDayPicker(
  BuildContext context, {
  required int initial,
  required int first,
  required int last,
  required int today,
  required String title,
}) =>
    showDialog<int>(
      context: context,
      builder: (dialog) => QrDayPicker(
        initial: initial,
        first: first,
        last: last,
        today: today,
        title: title,
        onPicked: (day) => Navigator.of(dialog).pop(day),
        onCancel: () => Navigator.of(dialog).pop(),
      ),
    );

/// A month of days, from [first] to [last]. [initial] shows filled, [today] ringed.
class QrDayPicker extends StatefulWidget {
  const QrDayPicker({
    super.key,
    required this.initial,
    required this.first,
    required this.last,
    required this.today,
    required this.title,
    required this.onPicked,
    this.onCancel,
  });

  final int initial;
  final int first;
  final int last;
  final int today;
  final String title;
  final ValueChanged<int> onPicked;
  final VoidCallback? onCancel;

  @override
  State<QrDayPicker> createState() => _QrDayPickerState();
}

class _QrDayPickerState extends State<QrDayPicker> {
  /// The shown month, as its first date.
  late DateTime _month;

  /// [QrDayPicker.initial] held inside the range.
  int get _shown => widget.last < widget.first
      ? widget.first
      : widget.initial.clamp(widget.first, widget.last);

  @override
  void initState() {
    super.initState();
    final d = dateOfDay(_shown);
    _month = DateTime(d.year, d.month);
  }

  bool get _canPrev => _dayOf(_month.year, _month.month, 1) > widget.first;

  bool get _canNext => _dayOf(_month.year, _month.month + 1, 0) < widget.last;

  void _step(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final y = _month.year;
    final m = _month.month;
    final length = DateTime(y, m + 1, 0).day;
    // Sunday first: Dart numbers Monday 1 to Sunday 7.
    final lead = DateTime(y, m, 1).weekday % 7;
    final cells = <Widget>[
      for (var i = 0; i < lead; i++) const SizedBox.shrink(),
      for (var d = 1; d <= length; d++) _cell(t, _dayOf(y, m, d), d),
    ];
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox.shrink());
    }
    final weekdays = DateFormat.E();
    // A narrow inset widens the day cells on a phone. The scroll view keeps a six-week month
    // and Cancel in reach on a short viewport, such as a landscape phone.
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
          horizontal: QuietRoomMetrics.space16,
          vertical: QuietRoomMetrics.space24),
      backgroundColor: t.surfaceRaised,
      surfaceTintColor: t.surfaceRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusLg),
        side: BorderSide(color: t.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(QuietRoomMetrics.space16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              QrHeading(widget.title, size: 20),
              const SizedBox(height: QuietRoomMetrics.space8),
              Row(children: [
                IconButton(
                  key: const ValueKey('qr-day-prev'),
                  tooltip: 'Previous month',
                  onPressed: _canPrev ? () => _step(-1) : null,
                  color: t.ink,
                  disabledColor: t.border,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(DateFormat('MMMM y').format(_month),
                      textAlign: TextAlign.center,
                      style: qrText(t,
                          size: 16,
                          weight: FontWeight.w600,
                          color: t.inkStrong)),
                ),
                IconButton(
                  key: const ValueKey('qr-day-next'),
                  tooltip: 'Next month',
                  onPressed: _canNext ? () => _step(1) : null,
                  color: t.ink,
                  disabledColor: t.border,
                  icon: const Icon(Icons.chevron_right),
                ),
              ]),
              const SizedBox(height: QuietRoomMetrics.space4),
              Row(children: [
                // 2026-12-06 is a Sunday: the seven days from it name the columns.
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: ExcludeSemantics(
                      child: Text(
                          weekdays
                              .format(DateTime(2026, 12, 6 + i))
                              .substring(0, 2),
                          textAlign: TextAlign.center,
                          style: qrText(t, size: 12, color: t.inkMuted)),
                    ),
                  ),
              ]),
              const SizedBox(height: QuietRoomMetrics.space4),
              for (var r = 0; r < cells.length; r += 7)
                Row(children: [
                  for (final c in cells.sublist(r, r + 7)) Expanded(child: c),
                ]),
              const SizedBox(height: QuietRoomMetrics.space8),
              Align(
                alignment: Alignment.centerRight,
                child: QrQuietLink(
                  key: const ValueKey('qr-day-cancel'),
                  label: 'Cancel',
                  onPressed: widget.onCancel,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(QuietRoomTokens t, int day, int dayOfMonth) {
    final open = day >= widget.first && day <= widget.last;
    final picked = day == _shown;
    final isToday = day == widget.today;
    final ink = picked
        ? t.heroInk
        : open
            ? t.ink
            : t.inkSubtle;
    final VoidCallback? pick = open ? () => widget.onPicked(day) : null;
    // excludeSemantics drops the InkWell's own tap action, so the Semantics carries it.
    return Semantics(
      key: ValueKey('qr-day-$day'),
      button: open,
      enabled: open,
      selected: picked,
      label: DateFormat('EEEE, MMMM d').format(dateOfDay(day)),
      onTap: pick,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusFull),
            onTap: pick,
            child: Ink(
              height: 44,
              decoration: BoxDecoration(
                color: picked ? t.heroFill : null,
                shape: BoxShape.circle,
                border: isToday && !picked
                    ? Border.all(
                        color: t.borderFocus,
                        width: QuietRoomMetrics.strokeControl)
                    : null,
              ),
              child: Center(
                child: Text('$dayOfMonth',
                    style: qrText(t,
                        size: 15,
                        weight: picked ? FontWeight.w600 : FontWeight.w400,
                        color: ink)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
