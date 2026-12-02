import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_guest_portal/domain/stay.dart';

import 'support/fixtures.dart';

void main() {
  group('GuestStay reads the portal content and the villa summary', () {
    final s = GuestStay.fromJson(
        guestUuid,
        stayJson(
            checkIn: '2026-12-03',
            checkOut: '2026-12-07',
            portal: portalJson(heroImageUrl: 'https://img.test/hero.jpg')));

    test('villa category, adults, children under 3 and reservation id', () {
      expect(s.villaCategory, 'Private 3-Bedroom Villa');
      expect(s.adults, 2);
      expect(s.childrenUnder3, 1);
      expect(s.reservationCode, 'KL-4821');
    });

    test('welcome, directory, map, stay times and contacts', () {
      final p = s.portal;
      expect(p.welcomeTitle.en, 'Welcome to the resort');
      expect(p.heroImageUrl, 'https://img.test/hero.jpg');
      expect(p.houseRules.es, 'Silencio de 11 PM a 7 AM');
      expect(p.hasDirectory, isTrue);
      expect(p.mapUrl, 'https://maps.test/resort');
      expect(p.hasMap, isTrue);
      expect(p.checkInTime, '15:00');
      expect(p.checkOutTime, '11:00');
      expect(p.contacts.reservationsEmail, 'stay@resort.test');
      expect(p.contacts.socials.map((e) => e.$1),
          [SocialNetwork.instagram, SocialNetwork.spotify]);
    });

    test('featured slides keep their target', () {
      final [first, second] = s.portal.slides;
      expect(first.targetServiceId, 'spa');
      expect(first.externalUrl, isNull);
      expect(second.externalUrl, 'https://journal.test');
      expect(second.isBundledAsset, isTrue);
    });
  });

  test('an unconfigured portal is empty, never invented', () {
    final p = PortalContent.fromJson(null);
    expect(p.welcomeTitle.isEmpty, isTrue);
    expect(p.hasDirectory, isFalse);
    expect(p.hasMap, isFalse);
    expect(p.slides, isEmpty);
    expect(p.contacts.socials, isEmpty);
  });

  group('StayCheckIn windows', () {
    StayCheckIn flow(Map<String, dynamic> extra) =>
        StayCheckIn.fromJson({...checkInJson(), ...extra});
    final arrival = DateTime.utc(2026, 12, 3);
    final departure = DateTime.utc(2026, 12, 7);

    test('check-in opens N days before arrival, before arrival only', () {
      final f = flow({});
      expect(f.opensOn, DateTime.utc(2026, 12, 1));
      expect(f.canCheckIn(DateTime.utc(2026, 11, 30), StayPhase.preArrival),
          isFalse);
      expect(f.canCheckIn(DateTime.utc(2026, 12, 1), StayPhase.preArrival),
          isTrue);
      expect(f.canCheckIn(arrival, StayPhase.inStay), isFalse);
    });

    test('a completed check-in is not offered again', () {
      final f = flow({
        'digitalCheckIn': {'status': 'COMPLETED', 'outcome': 'VILLA_PREPARING'}
      });
      expect(f.completed, isTrue);
      expect(f.villaPreparing, isTrue);
      expect(f.canCheckIn(DateTime.utc(2026, 12, 2), StayPhase.preArrival),
          isFalse);
    });

    test('express check-out only in house, on the departure day', () {
      final f = flow({});
      expect(f.canCheckOut(departure, StayPhase.inStay, departure), isTrue);
      expect(
          f.canCheckOut(DateTime.utc(2026, 12, 6), StayPhase.inStay, departure),
          isFalse);
      expect(
          flow({'selfCheckOutRequestedAt': '2026-12-07T10:00:00Z'})
              .canCheckOut(departure, StayPhase.inStay, departure),
          isFalse);
      expect(
          flow({
            'checkInOptions': {
              ...checkInJson()['checkInOptions'] as Map,
              'allowSelfCheckOut': false
            }
          }).canCheckOut(departure, StayPhase.inStay, departure),
          isFalse);
    });

    test('waiver signed and ID uploaded flags', () {
      final f = flow({
        'releaseWaiver': {'signed': true, 'signedByName': 'Ana Ruiz'},
        'digitalCheckIn': {'status': 'COMPLETED', 'idDocumentUploaded': true},
      });
      expect(f.waiverSigned, isTrue);
      expect(f.waiverSignedBy, 'Ana Ruiz');
      expect(f.idUploaded, isTrue);
      expect(f.waiverText.en, 'I release the resort');
    });
  });
}
