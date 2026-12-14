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

  group('ReservationSource', () {
    test('unknown or missing values read as DIRECT_STANDARD', () {
      expect(ReservationSource.parse(null), ReservationSource.directStandard);
      expect(ReservationSource.parse('ota'), ReservationSource.directStandard);
      expect(ReservationSource.parse('OTA'), ReservationSource.ota);
      expect(ReservationSource.parse('MARKETING_AGENCY'),
          ReservationSource.marketingAgency);
    });

    test('a stay source keeps only the detail of its source', () {
      final source = StaySource.fromJson({
        'source': 'OTA',
        'otaChannel': 'AIRBNB',
        'agencyName': null,
        'needsReview': true,
        'setByStaff': false,
      });
      expect(source.source, ReservationSource.ota);
      expect(source.otaChannel, OtaChannel.airbnb);
      expect(source.needsReview, isTrue);
      expect(StaySource.fromJson(null).source, ReservationSource.directStandard);
    });
  });

  group('PackageInclusion', () {
    test('missing quantity is 1 and flags default to off', () {
      final inclusion = PackageInclusion.fromJson({'source': 'DIRECT_VPO'});
      expect(inclusion.source, ReservationSource.directVpo);
      expect(inclusion.quantity, 1);
      expect(inclusion.perNight, isFalse);
      expect(inclusion.choiceGroup, isNull);
    });

    test('choice codes are trimmed and upper-cased; blank codes are null', () {
      const inclusion = PackageInclusion(
          source: ReservationSource.directVpo,
          choiceGroup: ' bespoke_choice ',
          choiceOption: '   ');
      final json = inclusion.toJson();
      expect(json['choiceGroup'], 'BESPOKE_CHOICE');
      expect(json['choiceOption'], isNull);
      expect(json['source'], 'DIRECT_VPO');
      expect(json.containsKey('ratePlan'), isFalse);
    });

    test('a list without packageInclusions is empty', () {
      expect(PackageInclusion.listFrom(const {}), isEmpty);
    });
  });

  group('source inclusion matrix cell', () {
    const breakfastVpo =
        PackageInclusion(source: ReservationSource.directVpo, perNight: true);

    test('a new source copies the shape of the service inclusion', () {
      final list = PackageInclusion.withSourceQuantity(
          [breakfastVpo], ReservationSource.ota, 1);
      expect(list.map((i) => '${i.source.wire} ${i.quantity} ${i.perNight}'),
          ['DIRECT_VPO 1 true', 'OTA 1 true']);
    });

    test('a quantity updates the first inclusion of the source; 0 removes all',
        () {
      const golf = PackageInclusion(
          source: ReservationSource.directVpo,
          quantity: 2,
          choiceGroup: 'BESPOKE_CHOICE',
          choiceOption: 'GOLF');
      final three = PackageInclusion.withSourceQuantity(
          [golf], ReservationSource.directVpo, 3);
      expect(three.single.quantity, 3);
      expect(three.single.choiceOption, 'GOLF');
      expect(
          PackageInclusion.withSourceQuantity(
              [golf, golf], ReservationSource.directVpo, 0),
          isEmpty);
      expect(PackageInclusion.quantityFor([golf], ReservationSource.ota), 0);
      expect(PackageInclusion.quantityFor([golf], ReservationSource.directVpo), 2);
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
