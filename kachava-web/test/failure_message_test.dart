import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/core/i18n/l10n.dart';
import 'package:kachava_guest_portal/data/guest_api.dart';
import 'package:kachava_guest_portal/presentation/common/widgets.dart';

void main() {
  const l10n = L10n(Lang.en);

  test('a rejected write names the reason the server gave', () {
    const result = ApiFailed<void>(
        FailureKind.invalid, '12:00 on 2027-01-01 is fully booked');

    expect(failureMessage(l10n, result),
        'Check the details · 12:00 on 2027-01-01 is fully booked');
  });

  test('without a reason it stays one line', () {
    expect(failureMessage(l10n, const ApiFailed<void>(FailureKind.invalid)),
        'Check the details');
  });
}
