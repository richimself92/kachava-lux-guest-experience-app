import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/core/i18n/l10n.dart';
import 'package:kachava_guest_portal/domain/guest_extras.dart';
import 'package:kachava_guest_portal/presentation/forms/guest_extras_fields.dart';

const _policy = PetPolicy(maxPets: 2, maxCombinedLbs: 20);

Future<PetsDraft> _pump(WidgetTester tester,
    {PetPolicy? policy = _policy, bool showIssues = false}) async {
  final draft = PetsDraft()..travelling = true;
  draft.pets.add(PetDraft());
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: StatefulBuilder(
          builder: (context, setState) => PetsFields(
            l10n: const L10n(Lang.en),
            draft: draft,
            policy: policy,
            showIssues: showIssues,
            update: setState,
          ),
        ),
      ),
    ),
  ));
  return draft;
}

void main() {
  test('the pet policy reads from the stay and checks the combined weight', () {
    expect(PetPolicy.fromJson({'maxPets': 2, 'maxCombinedLbs': 20}), _policy);
    expect(PetPolicy.fromJson(null), isNull);
    final draft = PetsDraft()..travelling = true;
    draft.pets.addAll([
      PetDraft()
        ..name = 'Luna'
        ..weightLbs = 12,
      PetDraft()
        ..name = 'Max'
        ..weightLbs = 9,
    ]);
    expect(draft.fits(_policy), isFalse, reason: '21 lb > 20 lb combined');
    draft.pets.last.weightLbs = 8;
    expect(draft.fits(_policy), isTrue);
    expect(draft.fits(null), isTrue, reason: 'no policy, no limit');
  });

  testWidgets('the pets step states the limit and stops at the maximum',
      (tester) async {
    await _pump(tester);
    expect(find.text('Up to 2 pets · 20 lb combined'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pets-add')));
    await tester.pump();
    expect(find.byKey(const Key('pet-1-name')), findsOneWidget);
    expect(find.byKey(const Key('pets-add')), findsNothing,
        reason: 'two pets is the most the villa accepts');
  });

  testWidgets('too heavy together reads as an issue', (tester) async {
    await _pump(tester, showIssues: true);
    await tester.enterText(find.byKey(const Key('pet-0-name')), 'Luna');
    await tester.enterText(find.byKey(const Key('pet-0-weight')), '25');
    await tester.pump();
    expect(find.text('Over 20 lb combined'), findsOneWidget);
  });

  testWidgets('without a policy nothing is stated', (tester) async {
    await _pump(tester, policy: null);
    expect(find.textContaining('lb combined'), findsNothing);
  });
}
