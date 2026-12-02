import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/domain/stay_checkin.dart';
import 'package:kachava_admin_dashboard/domain/stay_package.dart';
import 'package:kachava_admin_dashboard/presentation/workspaces/settings_portal_validators.dart';

void main() {
  group('RatePlan', () {
    test('unknown, missing or lower-case values read as STANDARD', () {
      expect(RatePlan.parse(null), RatePlan.standard);
      expect(RatePlan.parse('vpo'), RatePlan.standard);
      expect(RatePlan.parse('GOLD'), RatePlan.standard);
      expect(RatePlan.parse('VPO'), RatePlan.vpo);
    });
  });

  group('PackageInclusion', () {
    test('missing quantity is 1 and flags default to off', () {
      final inclusion = PackageInclusion.fromJson({'ratePlan': 'VPO'});
      expect(inclusion.quantity, 1);
      expect(inclusion.perNight, isFalse);
      expect(inclusion.choiceGroup, isNull);
    });

    test('choice codes are trimmed and upper-cased; blank codes are null', () {
      const inclusion = PackageInclusion(
          ratePlan: RatePlan.vpo,
          choiceGroup: ' bespoke_choice ',
          choiceOption: '   ');
      final json = inclusion.toJson();
      expect(json['choiceGroup'], 'BESPOKE_CHOICE');
      expect(json['choiceOption'], isNull);
      expect(json['ratePlan'], 'VPO');
    });

    test('a list without packageInclusions is empty', () {
      expect(PackageInclusion.listFrom(const {}), isEmpty);
    });
  });

  group('PackageEntitlement', () {
    test('the server remaining wins', () {
      final e = PackageEntitlement.fromJson({
        'serviceId': 'golf',
        'includedQuantity': 2,
        'usedQuantity': 0,
        'remainingQuantity': 0,
      });
      expect(e.remainingQuantity, 0);
    });

    test('without a server remaining it never goes negative', () {
      // A stay shortened after breakfasts were used: 2 included, 3 used.
      final e = PackageEntitlement.fromJson(
          {'serviceId': 'breakfast', 'includedQuantity': 2, 'usedQuantity': 3});
      expect(e.remainingQuantity, 0);
    });

    test('missing quantities read as zero', () {
      final e = PackageEntitlement.fromJson({'serviceId': 'yacht'});
      expect(e.includedQuantity, 0);
      expect(e.usedQuantity, 0);
      expect(e.remainingQuantity, 0);
    });
  });

  group('DigitalCheckInStatus and ReleaseWaiverStatus', () {
    test('an empty block is not completed nor signed', () {
      final checkIn = DigitalCheckInStatus.fromJson(const {});
      expect(checkIn.completed, isFalse);
      expect(checkIn.completedAt, isNull);
      expect(checkIn.idDocumentUploaded, isFalse);
      final waiver = ReleaseWaiverStatus.fromJson(const {});
      expect(waiver.signed, isFalse);
      expect(waiver.signedAt, isNull);
    });

    test('garbage dates read as null instead of throwing', () {
      final checkIn = DigitalCheckInStatus.fromJson(
          {'status': 'COMPLETED', 'completedAt': 'yesterday'});
      expect(checkIn.completed, isTrue);
      expect(checkIn.completedAt, isNull);
      final waiver = ReleaseWaiverStatus.fromJson(
          {'signed': true, 'signedAt': 'not-a-date', 'signedByName': 'Ana'});
      expect(waiver.signedAt, isNull);
      expect(waiver.signedByName, 'Ana');
    });

    test('dates are read in UTC', () {
      final checkIn = DigitalCheckInStatus.fromJson({
        'status': 'COMPLETED',
        'completedAt': '2026-11-21T10:00:00-05:00',
      });
      expect(checkIn.completedAt, DateTime.utc(2026, 11, 21, 15));
    });
  });

  group('PortalValidators', () {
    const v = PortalValidators(false);

    test('links: empty clears; only full http(s) URLs with a domain', () {
      expect(v.link(''), isNull);
      expect(v.link('   '), isNull);
      expect(v.link(' https://www.instagram.com/kachavalux_/ '), isNull);
      expect(v.link('http://kachavalux.com'), isNull);
      expect(v.link('instagram.com/kachavalux_'), isNotNull);
      expect(v.link('ftp://kachavalux.com'), isNotNull);
      expect(v.link('https://localhost'), isNotNull);
      expect(v.link('javascript:alert(1)'), isNotNull);
    });

    test('emails: empty is allowed; otherwise name@domain.tld', () {
      expect(v.email(''), isNull);
      expect(v.email(' reservations@kachavalux.com '), isNull);
      expect(v.email('reservations@kachavalux'), isNotNull);
      expect(v.email('reserva tions@kachavalux.com'), isNotNull);
      expect(v.email('@kachavalux.com'), isNotNull);
    });

    test('a required image cannot be blank', () {
      expect(v.requiredImage('  '), isNotNull);
      expect(v.requiredImage(null), isNotNull);
      expect(v.requiredImage('catalog/services/x.jpg'), isNull);
    });

    test('messages follow the language', () {
      expect(const PortalValidators(true).link('x'),
          isNot(const PortalValidators(false).link('x')));
    });
  });
}
