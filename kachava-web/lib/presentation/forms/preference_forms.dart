import 'package:flutter/material.dart';

import '../../application/portal_controller.dart';
import '../../core/i18n/l10n.dart';
import '../../core/theme/kachava_colors.dart';
import '../../data/guest_api.dart';
import '../../domain/catalog.dart';
import '../../domain/dietary.dart';
import '../../domain/guest_extras.dart';
import '../../domain/requests.dart';
import '../../domain/resort_clock.dart';
import '../../domain/room_choices.dart';
import '../../domain/service_questions.dart';
import '../../domain/stay.dart';
import '../common/widgets.dart';
import 'diet_allergy_fields.dart';
import 'form_scaffold.dart';
import 'guest_extras_fields.dart';
import 'preference_picker.dart';
import 'room_choices_picker.dart';

/// Items already chosen for a PREFERENCE service.
/// The guest's live bookings of [s] (one per chosen item).
Iterable<GuestBooking> _savedBookings(PortalController c, CatalogService s) =>
    (c.stay?.bookings ?? const <GuestBooking>[]).where((b) =>
        b.serviceId == s.id &&
        b.itemId != null &&
        bookingStatusOf(b.status) != RequestStatus.cancelled);

Set<String> savedChoices(PortalController c, CatalogService s) =>
    {for (final b in _savedBookings(c, s)) b.itemId!};

/// Saves the choices: one booking per newly chosen item (PREFERENCE usage),
/// each with the answers to the service's questions (e.g. the bedroom), then
/// withdraws the items no longer chosen, so a changed choice replaces the
/// earlier one instead of hiding behind it. When [answersChanged] (a new
/// bedroom), the items already chosen are booked again with the new answers.
Future<ApiResult<void>> saveChoices(
    PortalController c, CatalogService s, Set<String> selected,
    {Answers answers = const {}, bool answersChanged = false}) async {
  final day = c.stay?.checkIn ?? c.clock.today();
  final saved = _savedBookings(c, s).toList();
  final already =
      answersChanged ? const <String>{} : {for (final b in saved) b.itemId!};
  final questions = bookingQuestions(s.questions);
  for (final itemId in selected.difference(already)) {
    final r = await c.createBooking({
      'serviceId': s.id,
      'itemId': itemId,
      'scheduledDate': ResortClock.isoDay(day),
      if (questions.isNotEmpty)
        'metadata': {'answers': cleanAnswers(questions, answers)},
    });
    if (r is ApiFailed) return r;
  }
  for (final b
      in saved.where((b) => answersChanged || !selected.contains(b.itemId))) {
    final r = await c.cancelBooking(b.id);
    if (r is ApiFailed) return r;
  }
  return const ApiOk(null);
}

/// Saves per-answer choices (e.g. pillows per bedroom): one booking per new
/// (item, answer) pair, then withdraws the pairs no longer chosen.
Future<ApiResult<void>> saveRoomChoices(PortalController c, CatalogService s,
    ServiceQuestion q, RoomChoices wanted) async {
  final day = c.stay?.checkIn ?? c.clock.today();
  final changes = roomChanges(_savedBookings(c, s).toList(), wanted, q);
  for (final (itemId, room) in changes.add) {
    final r = await c.createBooking({
      'serviceId': s.id,
      'itemId': itemId,
      'scheduledDate': ResortClock.isoDay(day),
      'metadata': {
        'answers': {q.id: room}
      },
    });
    if (r is ApiFailed) return r;
  }
  for (final b in changes.withdraw) {
    final r = await c.cancelBooking(b.id);
    if (r is ApiFailed) return r;
  }
  return const ApiOk(null);
}

/// The saved per-answer choices of [s], or empty when it is not chosen so.
RoomChoices savedRoomChoices(PortalController c, CatalogService s) {
  final q = roomQuestion(s);
  return q == null ? {} : roomChoicesOf(_savedBookings(c, s), q);
}

bool _anyRoom(RoomChoices rooms) => rooms.values.any((v) => v.isNotEmpty);

/// "Change until Nov 2, 18:00" from the admin change deadline.
String? changeDeadline(PortalController c, CatalogService s) {
  final hours = s.changeDeadlineHours;
  final checkIn = c.stay?.checkIn;
  if (hours == null || checkIn == null) return null;
  final at = checkIn.subtract(Duration(hours: hours));
  return c.l10n.changeUntil('${c.l10n.date(at)}, ${c.l10n.clock(at)}');
}

/// Choice cards with photo (radio or checkbox).
class PreferenceChoices extends StatelessWidget {
  const PreferenceChoices({
    super.key,
    required this.l10n,
    required this.service,
    required this.selected,
    required this.onChanged,
    this.footerOf,
  });

  final L10n l10n;
  final CatalogService service;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  /// Extra content inside an item's card (null = none).
  final Widget? Function(CatalogItem item)? footerOf;

  @override
  Widget build(BuildContext context) {
    if (service.items.isEmpty) return OneLineState(message: l10n.noItems);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in service.items)
          ChoiceCard(
            key: Key('choice-${item.id}'),
            multiple: service.multipleChoice,
            selected: selected.contains(item.id),
            title: l10n.text(item.name),
            subtitle: l10n.text(item.description),
            subtitleLines: 4,
            leadingWidth: 112,
            footer: footerOf?.call(item),
            leading: item.image == null
                ? null
                : ServicePhoto.product(image: item.image, l10n: l10n),
            onTap: () {
              if (service.multipleChoice) {
                final next = {...selected};
                next.contains(item.id)
                    ? next.remove(item.id)
                    : next.add(item.id);
                onChanged(next);
              } else {
                onChanged({item.id});
              }
            },
          ),
      ],
    );
  }
}

/// PREFERENCE service opened from Services: choose → "Save".
class PreferenceForm extends StatefulWidget {
  const PreferenceForm(
      {super.key,
      required this.controller,
      required this.service,
      required this.title});

  final PortalController controller;
  final CatalogService service;
  final String title;

  @override
  State<PreferenceForm> createState() => _PreferenceFormState();
}

class _PreferenceFormState extends State<PreferenceForm> {
  late Set<String> _selected = savedChoices(widget.controller, widget.service);
  late final ServiceQuestion? _room = roomQuestion(widget.service);
  late RoomChoices _rooms = savedRoomChoices(widget.controller, widget.service);
  late final List<ServiceQuestion> _questions =
      bookingQuestions(widget.service.questions);
  Answers _answers = {};
  bool _answersChanged = false;
  bool _busy = false;
  bool _showIssues = false;
  String? _error;

  Future<void> _save() async {
    final l10n = widget.controller.l10n;
    if (_room == null && missingAnswers(_questions, _answers).isNotEmpty) {
      setState(() => _showIssues = true);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = _room == null
        ? await saveChoices(widget.controller, widget.service, _selected,
            answers: _answers, answersChanged: _answersChanged)
        : await saveRoomChoices(
            widget.controller, widget.service, _room, _rooms);
    if (!mounted) return;
    if (result is ApiFailed<void>) {
      setState(() {
        _busy = false;
        _error = failureMessage(l10n, result);
      });
      return;
    }
    Navigator.of(context).pop();
    showPortalToast(context, l10n.choiceSaved);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.controller.l10n;
    final deadline = changeDeadline(widget.controller, widget.service);
    return FormScaffold(
      l10n: l10n,
      title: widget.title,
      busy: _busy,
      error: _error,
      onRetry: _save,
      primaryLabel: l10n.save,
      onPrimary: (_room == null ? _selected.isNotEmpty : _anyRoom(_rooms))
          ? _save
          : null,
      children: [
        if (deadline != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(deadline,
                style:
                    const TextStyle(fontSize: 14, color: KachavaColors.muted)),
          ),
        if (_room != null)
          RoomChoicesPicker(
            l10n: l10n,
            service: widget.service,
            question: _room,
            rooms: _rooms,
            onChanged: (v) => setState(() => _rooms = v),
            bedrooms: widget.controller.stay?.villaBedrooms,
          )
        else
          PreferencePicker(
            l10n: l10n,
            service: widget.service,
            selected: _selected,
            onChanged: (v) => setState(() => _selected = v),
            answers: _answers,
            onAnswers: (a) => setState(() {
              _answers = a;
              _answersChanged = true;
            }),
            bedrooms: widget.controller.stay?.villaBedrooms,
            showIssues: _showIssues,
          ),
      ],
    );
  }
}

/// 1.2 Preferences: diet (dropdown, "No restrictions" explicit) & allergen
/// chips, then one page per active PREFERENCE service. Each page is saved
/// when leaving it.
class PreferencesWizard extends StatefulWidget {
  const PreferencesWizard({
    super.key,
    required this.controller,
    required this.services,
    required this.title,
  });

  final PortalController controller;
  final List<CatalogService> services;
  final String title;

  @override
  State<PreferencesWizard> createState() => _PreferencesWizardState();
}

class _PreferencesWizardState extends State<PreferencesWizard> {
  late DietAnswer _diet;
  late AllergyAnswer _allergies;
  late final List<Set<String>> _choices;
  late final List<RoomChoices> _rooms = [
    for (final s in widget.services) savedRoomChoices(widget.controller, s)
  ];
  late final List<Answers> _answers = [for (final _ in widget.services) {}];
  late final List<bool> _answersChanged = [
    for (final _ in widget.services) false
  ];
  late final CelebrationDraft _celebration =
      CelebrationDraft.fromJson(widget.controller.stay?.celebration);
  late final PetsDraft _pets = PetsDraft.fromJson(widget.controller.stay?.pets);
  int _page = 0;

  /// Diet & allergies, celebration and pets come before the services.
  static const int _ownPages = 3;
  bool _busy = false;
  bool _showIssues = false;
  String? _error;

  int get _pages => _ownPages + widget.services.length;
  bool get _last => _page == _pages - 1;

  @override
  void initState() {
    super.initState();
    final stay = widget.controller.stay;
    _diet = DietAnswer.fromStored(stay?.dietary ?? '');
    _allergies = AllergyAnswer.fromStored(stay?.allergies ?? const []);
    _choices = [
      for (final s in widget.services) savedChoices(widget.controller, s)
    ];
  }

  Future<void> _savePage() async {
    final l10n = widget.controller.l10n;
    if (_page == 0 && !_diet.isComplete) {
      setState(() => _showIssues = true);
      return;
    }
    final incomplete = switch (_page) {
      1 => !_celebration.isComplete,
      2 => !_pets.isComplete || !_pets.fits(widget.controller.stay?.petPolicy),
      0 => false,
      _ => roomQuestion(widget.services[_page - _ownPages]) == null &&
          missingAnswers(
                  bookingQuestions(
                      widget.services[_page - _ownPages].questions),
                  _answers[_page - _ownPages])
              .isNotEmpty,
    };
    if (incomplete) {
      setState(() => _showIssues = true);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final ApiResult<void> result;
    if (_page == 0) {
      result = await widget.controller
          .savePreferences(_diet.toStored(), _allergies.toStored());
    } else if (_page == 1) {
      result =
          await widget.controller.savePersonalization(_celebration.toJson());
    } else if (_page == 2) {
      result = await widget.controller.savePersonalization(_pets.toJson());
    } else {
      final i = _page - _ownPages;
      final room = roomQuestion(widget.services[i]);
      result = room != null
          ? await saveRoomChoices(
              widget.controller, widget.services[i], room, _rooms[i])
          : await saveChoices(
              widget.controller, widget.services[i], _choices[i],
              answers: _answers[i], answersChanged: _answersChanged[i]);
      if (result is ApiOk<void>) _answersChanged[i] = false;
    }
    if (!mounted) return;
    if (result is ApiFailed<void>) {
      setState(() {
        _busy = false;
        _error = failureMessage(l10n, result);
      });
      return;
    }
    if (_last) {
      Navigator.of(context).pop();
      showPortalToast(context, l10n.preferencesSaved);
      return;
    }
    setState(() {
      _busy = false;
      _showIssues = false;
      _page++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.controller.l10n;
    final service =
        _page < _ownPages ? null : widget.services[_page - _ownPages];
    final deadline =
        service == null ? null : changeDeadline(widget.controller, service);
    return FormScaffold(
      l10n: l10n,
      title: widget.title,
      page: _page,
      pages: _pages,
      busy: _busy,
      error: _error,
      onRetry: _savePage,
      onBack: _page == 0 ? null : () => setState(() => _page--),
      info: switch (_page) {
        0 => l10n.dietInfo,
        2 => l10n.petsInfo,
        _ => null,
      },
      primaryLabel: _last ? l10n.save : l10n.nextPage,
      onPrimary: _savePage,
      children: _page == 1
          ? [
              CelebrationFields(
                l10n: l10n,
                draft: _celebration,
                today: widget.controller.clock.today(),
                showIssues: _showIssues,
                update: setState,
              ),
            ]
          : _page == 2
              ? [
                  PetsFields(
                    l10n: l10n,
                    draft: _pets,
                    policy: widget.controller.stay?.petPolicy,
                    showIssues: _showIssues,
                    update: setState,
                  ),
                ]
              : service == null
                  ? [
                      DietAllergyFields(
                        l10n: l10n,
                        diet: _diet,
                        allergies: _allergies,
                        showIssues: _showIssues,
                        onDiet: (f) => setState(() => _diet = f(_diet)),
                        onAllergies: (f) =>
                            setState(() => _allergies = f(_allergies)),
                      ),
                    ]
                  : [
                      Text(l10n.text(service.name),
                          style: Theme.of(context).textTheme.titleMedium),
                      if (deadline != null)
                        Text(deadline,
                            style: const TextStyle(
                                fontSize: 14, color: KachavaColors.muted)),
                      const SizedBox(height: 8),
                      if (roomQuestion(service) case final room?)
                        RoomChoicesPicker(
                          key: ValueKey('room-picker-${service.id}'),
                          l10n: l10n,
                          service: service,
                          question: room,
                          rooms: _rooms[_page - _ownPages],
                          onChanged: (v) =>
                              setState(() => _rooms[_page - _ownPages] = v),
                          bedrooms: widget.controller.stay?.villaBedrooms,
                        )
                      else
                        PreferencePicker(
                          key: ValueKey('pref-picker-${service.id}'),
                          l10n: l10n,
                          service: service,
                          selected: _choices[_page - _ownPages],
                          onChanged: (v) =>
                              setState(() => _choices[_page - _ownPages] = v),
                          answers: _answers[_page - _ownPages],
                          onAnswers: (a) => setState(() {
                            _answers[_page - _ownPages] = a;
                            _answersChanged[_page - _ownPages] = true;
                          }),
                          bedrooms: widget.controller.stay?.villaBedrooms,
                          showIssues: _showIssues,
                        ),
                    ],
    );
  }
}

/// 3.2 Rate your stay (optional).
class RatingForm extends StatefulWidget {
  const RatingForm({super.key, required this.controller, required this.title});
  final PortalController controller;
  final String title;

  @override
  State<RatingForm> createState() => _RatingFormState();
}

class _RatingFormState extends State<RatingForm> {
  int _rating = 0;
  final TextEditingController _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = widget.controller.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.controller.sendRating(_rating, _note.text);
    if (!mounted) return;
    if (result is ApiFailed<void>) {
      setState(() {
        _busy = false;
        _error = failureMessage(l10n, result);
      });
      return;
    }
    Navigator.of(context).pop();
    showPortalToast(context, l10n.ratingSent);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.controller.l10n;
    return FormScaffold(
      l10n: l10n,
      title: widget.title,
      busy: _busy,
      error: _error,
      onRetry: _send,
      info: l10n.rateInfo,
      primaryLabel: l10n.send,
      onPrimary: _rating == 0 ? null : _send,
      children: [
        LabeledField(
          label: l10n.rating,
          child: Wrap(
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  key: Key('star-$i'),
                  tooltip: l10n.stars(i),
                  constraints:
                      const BoxConstraints.tightFor(width: 48, height: 48),
                  isSelected: i <= _rating,
                  onPressed: () => setState(() => _rating = i),
                  icon: Icon(i <= _rating ? Icons.star : Icons.star_border,
                      color: KachavaColors.primary, size: 30),
                ),
            ],
          ),
        ),
        LabeledField(
          label: l10n.notes,
          child: TextField(controller: _note, maxLines: 3, maxLength: 500),
        ),
      ],
    );
  }
}
