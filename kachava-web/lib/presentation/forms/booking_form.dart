import 'package:flutter/material.dart';

import '../../application/portal_controller.dart';
import '../../core/i18n/l10n.dart';
import '../../core/theme/kachava_theme.dart';
import '../../data/guest_api.dart';
import '../../domain/catalog.dart';
import '../../domain/forms.dart';
import '../../domain/stay.dart';
import '../common/widgets.dart';
import '../../domain/service_questions.dart';
import 'dish_picker.dart';
import 'form_scaffold.dart';
import 'question_fields.dart';
import 'stay_day_chips.dart';
import '../services/included_label.dart';
import '../services/service_actions.dart' show primaryLabel;

/// BOOKING: [option] → date → time slot → people → configured questions
/// → Review → "Book". Up to 4 fields share one page. With [changing] it
/// re-sends a REQUESTED booking: prefilled date, time and people only.
class BookingForm extends StatefulWidget {
  const BookingForm({
    super.key,
    required this.controller,
    required this.service,
    required this.title,
    this.changing,
  });

  final PortalController controller;
  final CatalogService service;
  final String title;
  final GuestBooking? changing;

  @override
  State<BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends State<BookingForm> {
  final BookingDraft _draft = BookingDraft();
  late final List<BookingFieldSpec> _fields = widget.changing == null
      ? bookingFields(widget.service)
      : changeableBookingFields(widget.service);
  late final List<List<int>> _fieldPages =
      paginateFields([for (var i = 0; i < _fields.length; i++) i]);
  late final bool _hasOptions =
      widget.changing == null && widget.service.items.isNotEmpty;

  /// Dining menus: a dish per guest instead of one option.
  late final bool _dishes =
      widget.changing == null && dishPerGuest(widget.service);

  /// Time slots other villas already fill on the chosen day.
  Set<String> _full = {};

  /// Extra questions (new bookings only): once per booking, then per guest.
  late final List<ServiceQuestion> _bookingQs = widget.changing == null
      ? bookingQuestions(widget.service.questions)
      : const [];
  late final List<ServiceQuestion> _guestQs = widget.changing == null
      ? guestQuestions(widget.service.questions)
      : const [];
  String? _itemId;
  int _page = 0;
  bool _busy = false;
  bool _showIssues = false;
  String? _error;

  int get _optionPages => _hasOptions ? 1 : 0;
  int get _questionStart => _optionPages + _fieldPages.length;
  int get _questionPages =>
      (_bookingQs.isEmpty ? 0 : 1) + (_guestQs.isEmpty ? 0 : _draft.guests);
  int get _pages => _questionStart + _questionPages + 1;
  bool get _isReview => _page == _pages - 1;
  bool get _isOptions => _hasOptions && _page == 0;
  bool get _isQuestions => !_isReview && _page >= _questionStart;
  List<int> get _pageFieldIdx => _fieldPages[_page - _optionPages];

  /// -1 = the booking-level page, else the guest index of a per-guest page.
  int get _questionGuest =>
      _page - _questionStart - (_bookingQs.isEmpty ? 0 : 1);

  Answers _guest(int i) {
    while (_draft.guestAnswers.length <= i) {
      _draft.guestAnswers.add({});
    }
    return _draft.guestAnswers[i];
  }

  bool get _questionsMissing => _questionGuest < 0
      ? missingAnswers(_bookingQs, _draft.answers).isNotEmpty
      : missingAnswers(_guestQs, _guest(_questionGuest),
              context: _draft.answers)
          .isNotEmpty;

  @override
  void initState() {
    super.initState();
    final changing = widget.changing;
    if (changing != null) {
      prefillBookingDraft(_draft, changing);
      return;
    }
    final a = widget.service.availability;
    final guests = widget.controller.stay?.guestsCount ?? 1;
    if (_fields.any((f) => f.field == BookingField.guests)) {
      _draft.guests = guests.clamp(a.minGuests ?? 1, a.maxGuests ?? 50);
    } else if (_guestQs.isNotEmpty) {
      _draft.guests = guests < 1 ? 1 : guests;
    }
  }

  Map<BookingField, FormIssue> _issuesFor(List<int> idx) => validateBooking(
      _draft,
      [for (final i in idx) _fields[i]],
      widget.service,
      widget.controller.clock.nowWall(),
      stay: _stayDays);

  /// Check-in and check-out days and times: no slot before check-in.
  StayHours get _hours {
    final stay = widget.controller.stay;
    return StayHours(
        checkIn: stay?.checkIn,
        checkOut: stay?.checkOut,
        checkInTime: stay?.portal.checkInTime,
        checkOutTime: stay?.portal.checkOutTime);
  }

  /// Arrival (or today once in house) through the departure day.
  DayRange get _stayDays => bookingDayRange(widget.controller.clock.today(),
      checkIn: widget.controller.stay?.checkIn,
      checkOut: widget.controller.stay?.checkOut);

  void _next() {
    if (_isOptions && (_dishes ? _draft.dishCount == 0 : _itemId == null)) {
      setState(() => _showIssues = true);
      return;
    }
    if (_isQuestions && _questionsMissing) {
      setState(() => _showIssues = true);
      return;
    }
    if (!_isOptions && !_isQuestions && _issuesFor(_pageFieldIdx).isNotEmpty) {
      setState(() => _showIssues = true);
      return;
    }
    setState(() {
      _showIssues = false;
      _page++;
    });
  }

  /// The arrival day, or today once the guest is in house.
  DateTime get _defaultDay {
    final today = widget.controller.clock.today();
    final checkIn = widget.controller.stay?.checkIn;
    return checkIn == null || checkIn.isBefore(today) ? today : checkIn;
  }

  Future<void> _submit() async {
    final l10n = widget.controller.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    final changing = widget.changing;
    final result = changing == null
        ? await widget.controller.createBooking(bookingPayload(
            _draft, widget.service, itemId: _itemId, defaultDay: _defaultDay))
        : await widget.controller
            .changeBooking(changing.id, bookingChangePayload(_draft, _fields));
    if (!mounted) return;
    switch (result) {
      case ApiOk():
        Navigator.of(context).pop();
        showPortalToast(
            context, changing == null ? l10n.bookingSent : l10n.requestChanged);
      case ApiFailed():
        setState(() {
          _busy = false;
          _error = failureMessage(l10n, result);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.controller.l10n;
    return FormScaffold(
      l10n: l10n,
      title: widget.title,
      page: _page,
      pages: _pages,
      busy: _busy,
      error: _error,
      onRetry: _submit,
      onBack: _page == 0 ? null : () => setState(() => _page--),
      primaryLabel: _isReview
          ? (widget.changing == null
              ? primaryLabel(l10n, widget.service)
              : l10n.change)
          : l10n.nextPage,
      onPrimary: _isReview ? _submit : _next,
      children: _isReview
          ? _review()
          : _isOptions
              ? _options()
              : _isQuestions
                  ? _questions()
                  : [for (final i in _pageFieldIdx) _field(i)],
    );
  }

  int get _maxDishes {
    final guests = widget.controller.stay?.guestsCount ?? 1;
    return guests < 1 ? 1 : guests;
  }

  /// Reads the full time slots of [day] (none when the service has no cap).
  Future<void> _loadFull(DateTime day) async {
    if (widget.service.availability.maxBookingsPerSlot == null) return;
    final result = await widget.controller.fullSlots(widget.service.id, day);
    if (!mounted || result is! ApiOk<List<String>>) return;
    setState(() {
      _full = result.value.toSet();
      if (_full.contains(_draft.time)) _draft.time = '';
    });
  }

  /// The item's price, or the included tag while the stay covers it.
  String? _itemPrice(CatalogItem item) =>
      includedItemLabelOf(widget.controller, widget.service.id, item.id) ??
      (item.priceUSD == null
          ? null
          : widget.controller.l10n.money(item.priceUSD!));

  List<Widget> _options() {
    final l10n = widget.controller.l10n;
    if (_dishes) {
      return [
        DishPicker(
          l10n: l10n,
          items: widget.service.items,
          chosen: _draft.dishes,
          maxDishes: _maxDishes,
          showIssue: _showIssues,
          onChanged: (id, n) => setState(() => _draft.dishes[id] = n),
        ),
      ];
    }
    return [
      for (final item in widget.service.items)
        ChoiceCard(
          key: Key('option-${item.id}'),
          selected: _itemId == item.id,
          title: l10n.text(item.name),
          subtitle: _itemPrice(item),
          leading: item.image == null
              ? null
              : ServicePhoto(image: item.image, l10n: l10n, radius: 8),
          onTap: () => setState(() {
            _itemId = item.id;
            final allowed = slotsFor(widget.service, item.id);
            if (!allowed.any((s) => s.start == _draft.time)) _draft.time = '';
          }),
        ),
      if (_showIssues && _itemId == null)
        IssueText(l10n.issue(FormIssue.required)),
    ];
  }

  Widget _field(int index) {
    final l10n = widget.controller.l10n;
    final spec = _fields[index];
    final issues =
        _showIssues ? _issuesFor([index]) : const <BookingField, FormIssue>{};
    final issue =
        issues[spec.field] == null ? null : l10n.issue(issues[spec.field]!);
    switch (spec.field) {
      case BookingField.date:
        return LabeledField(
          label: l10n.dateLabel,
          issue: issue,
          child: _dayPicker(l10n),
        );
      case BookingField.time:
        final slots =
            _hours.slots(slotsFor(widget.service, _itemId), _draft.day);
        return LabeledField(
          label: l10n.timeLabel,
          issue: issue,
          child: slots.isEmpty
              ? TextFormField(
                  key: const Key('booking-time'),
                  initialValue: _draft.time,
                  decoration: const InputDecoration(hintText: 'HH:MM'),
                  onChanged: (v) => _draft.time = v.trim(),
                )
              : slots.length > 8
                  ? _slotMenu(slots)
                  : Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final s in slots) _slotChip(l10n, s),
                      ],
                    ),
        );
      case BookingField.guests:
        final a = widget.service.availability;
        return LabeledField(
          label: l10n.people,
          issue: issue,
          child: QuantityStepper(
            key: const Key('booking-guests'),
            label: l10n.people,
            value: _draft.guests,
            min: a.minGuests ?? 1,
            max: a.maxGuests ?? 50,
            onChanged: (v) => setState(() => _draft.guests = v),
          ),
        );
      case BookingField.notes:
        return LabeledField(
          label: l10n.notes,
          child: TextFormField(
            key: const Key('booking-notes'),
            initialValue: _draft.notes,
            maxLines: 3,
            maxLength: 500,
            onChanged: (v) => _draft.notes = v,
          ),
        );
      case BookingField.dietary:
        return LabeledField(
          label: l10n.diet,
          child: TextFormField(
            initialValue: _draft.dietary,
            onChanged: (v) => _draft.dietary = v,
          ),
        );
      case BookingField.health:
        return LabeledField(
          label:
              spec.question == null ? l10n.health : l10n.text(spec.question!),
          child: TextFormField(
            initialValue: _draft.health[index] ?? '',
            onChanged: (v) => _draft.health[index] = v,
          ),
        );
    }
  }

  /// A time slot; full ones (other villas fill them) read "Fully booked".
  /// The reservation's days as choices; a calendar only without stay dates.
  Widget _dayPicker(L10n l10n) {
    final days = _stayDays;
    void pick(DateTime d) {
      setState(() => _draft.day = d);
      _loadFull(d);
    }

    final choices = stayDayChoices(
        widget.service, days, widget.controller.clock.nowWall(),
        hours: _hours);
    if (choices.isNotEmpty) {
      return StayDayChips(
          key: const Key('booking-date'),
          l10n: l10n,
          choices: choices,
          value: _draft.day,
          onChanged: pick);
    }
    return DateField(
        fieldKey: const Key('booking-date'),
        l10n: l10n,
        value: _draft.day,
        first: days.first,
        last: days.last,
        onChanged: pick);
  }

  Widget _slotChip(L10n l10n, TimeSlot s) {
    final full = _full.contains(s.start);
    return ChoiceChip(
      key: Key('slot-${s.start}'),
      label: full
          ? Column(mainAxisSize: MainAxisSize.min, children: [
              Text(l10n.time(s.start)),
              Text(l10n.fullyBooked, style: const TextStyle(fontSize: 12)),
            ])
          : Text(l10n.time(s.start)),
      selected: _draft.time == s.start,
      onSelected: full ? null : (_) => setState(() => _draft.time = s.start),
    );
  }

  /// Many slots (e.g. tee times every 20 minutes): one dropdown, not chips.
  Widget _slotMenu(List<TimeSlot> slots) => DropdownButtonFormField<String>(
        key: const Key('booking-time'),
        initialValue:
            slots.any((s) => s.start == _draft.time) ? _draft.time : null,
        menuMaxHeight: 320,
        items: [
          for (final s in slots.where((s) => !_full.contains(s.start)))
            DropdownMenuItem(
                value: s.start,
                child: Text(widget.controller.l10n.time(s.start))),
        ],
        onChanged: (v) => setState(() => _draft.time = v ?? ''),
      );

  List<Widget> _questions() {
    final l10n = widget.controller.l10n;
    final guest = _questionGuest;
    final bedrooms = widget.controller.stay?.villaBedrooms;
    if (guest < 0) {
      return [
        Text(l10n.bookingDetails,
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        QuestionFields(
          l10n: l10n,
          questions: _bookingQs,
          answers: _draft.answers,
          bedrooms: bedrooms,
          showIssues: _showIssues,
          onChanged: (a) => setState(() => _draft.answers = a),
        ),
      ];
    }
    return [
      Text(l10n.guestNumber(guest + 1, _draft.guests),
          key: Key('booking-guest-${guest + 1}'),
          style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      QuestionFields(
        key: ValueKey('guest-questions-$guest'),
        l10n: l10n,
        questions: _guestQs,
        answers: _guest(guest),
        context: _draft.answers,
        bedrooms: bedrooms,
        showIssues: _showIssues,
        keyPrefix: 'g${guest + 1}',
        onChanged: (a) => setState(() => _draft.guestAnswers[guest] = a),
      ),
    ];
  }

  List<Widget> _review() {
    final l10n = widget.controller.l10n;
    final item = widget.service.items.where((i) => i.id == _itemId).firstOrNull;
    final line = [
      if (dateToConfirm(widget.service)) l10n.dateToConfirm,
      if (_draft.day != null) l10n.date(_draft.day!),
      if (_draft.time.isNotEmpty) l10n.time(_draft.time),
      if (_draft.guests > 0) l10n.guests(_draft.guests),
    ].join(' · ');
    return [
      Text(l10n.review, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      Text(l10n.text(widget.service.name),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
      if (item != null && !_dishes)
        Text(l10n.text(item.name), style: const TextStyle(fontSize: 16)),
      for (final dish in widget.service.items)
        if ((_draft.dishes[dish.id] ?? 0) > 0)
          Text('${_draft.dishes[dish.id]} × ${l10n.text(dish.name)}',
              style: const TextStyle(fontSize: 16)),
      Text(line,
          key: const Key('booking-review-line'),
          style: const TextStyle(
              fontSize: 16, fontFeatures: KachavaTheme.tabular)),
      if (_draft.notes.trim().isNotEmpty)
        Text(_draft.notes.trim(), style: const TextStyle(fontSize: 15)),
    ];
  }
}
