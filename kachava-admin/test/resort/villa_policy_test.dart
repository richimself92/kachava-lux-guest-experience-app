import 'package:flutter_test/flutter_test.dart';
import 'package:kachava_admin_dashboard/domain/admin_service.dart';
import 'package:kachava_admin_dashboard/domain/admin_villa.dart';
import 'package:kachava_admin_dashboard/domain/reservation.dart';
import 'package:kachava_admin_dashboard/domain/villa_policy.dart';

AdminVilla _villa(Map<String, dynamic> extra) => AdminVilla.fromJson({
      'id': 'v1',
      'name': 'Villa 101',
      'category': 'Villa K’uhul — Divine',
      'capacity': 8,
      ...extra,
    });

void main() {
  group('villa category presets', () {
    test('8 villas in the 3 official Cloudbeds categories', () {
      expect(
          VillaCategoryPreset.all.map((p) => [p.code, p.name, p.villaCount]), [
        ['KUHUL', 'Villa K’uhul — Divine', 2],
        ['NAAY', 'Villa Náay — Dream', 4],
        ['KAAN', 'Villa Ka’an — Heaven', 2],
      ]);
      expect(
          VillaCategoryPreset.all.fold<int>(0, (n, p) => n + p.villaCount), 8);
      for (final p in VillaCategoryPreset.all) {
        expect([p.bedrooms, p.maxAdults, p.maxChildrenUnder3, p.capacity],
            [3, 6, 2, 8]);
      }
    });

    test('found by code or name, any apostrophe; the VIP ones are retired', () {
      expect(VillaCategoryPreset.of('KUHUL')!.name, 'Villa K’uhul — Divine');
      expect(VillaCategoryPreset.of("Villa K'uhul — Divine")!.code, 'KUHUL');
      expect(VillaCategoryPreset.of('villa naay - dream')!.code, 'NAAY');
      expect(VillaCategoryPreset.of('Ka´an')!.code, 'KAAN');
      expect(VillaCategoryPreset.of('KAAN_VIP'), isNull);
      expect(VillaCategoryPreset.of('Ka’an VIP'), isNull);
      expect(VillaCategoryPreset.of('Ocean'), isNull);
    });
  });

  group('occupancy', () {
    final vip = _villa({'maxAdults': 4, 'maxChildrenUnder3': 2, 'capacity': 6});

    test('fits within the policy', () {
      expect(occupancyIssue(vip, adults: 4, childrenUnder3: 2), isNull);
    });

    test('names the broken limit', () {
      expect(occupancyIssue(vip, adults: 5, childrenUnder3: 0),
          (kind: OccupancyLimit.adults, max: 4));
      expect(occupancyIssue(vip, adults: 1, childrenUnder3: 3),
          (kind: OccupancyLimit.childrenUnder3, max: 2));
      expect(occupancyIssue(vip, adults: 0, childrenUnder3: 0),
          (kind: OccupancyLimit.noAdult, max: 1));
    });

    test('a villa without the split falls back to capacity', () {
      final legacy = _villa({'capacity': 4});
      expect(occupancyIssue(legacy, adults: 4, childrenUnder3: 0), isNull);
      expect(occupancyIssue(legacy, adults: 4, childrenUnder3: 1),
          (kind: OccupancyLimit.total, max: 4));
    });
  });

  group('villa JSON', () {
    test('reads and writes the residence fields', () {
      final villa = _villa({
        'bedrooms': 2,
        'bathrooms': 3.5,
        'areaSqFt': 2560,
        'maxAdults': 4,
        'maxChildrenUnder3': 2,
        'heroImage': {'storagePath': 'catalog/villas/vip.jpg'},
        'highlights': {'en': 'Roman bath', 'es': 'Baño romano'},
      });
      expect(villa.bathrooms, 3.5);
      expect(villa.heroImagePath, 'catalog/villas/vip.jpg');
      final json = villa.toWriteJson();
      expect(json, containsPair('maxAdults', 4));
      expect(json, containsPair('bathrooms', 3.5));
      expect(json['heroImage'], 'catalog/villas/vip.jpg');
      expect(json['highlights'], {'en': 'Roman bath', 'es': 'Baño romano'});
    });

    test('a bare hero path and missing fields are tolerated', () {
      final villa = _villa({'heroImage': 'catalog/villas/a.jpg'});
      expect(villa.heroImagePath, 'catalog/villas/a.jpg');
      expect(villa.maxAdults, isNull);
      expect(_villa({}).toWriteJson()['heroImage'], isNull);
    });
  });

  group('stay package JSON', () {
    test('new reservation sends rate plan, party and code', () {
      const r = NewReservation(
        guestName: 'Vera',
        villaId: 'v1',
        checkIn: '2026-12-20',
        checkOut: '2026-12-24',
        ratePlan: RatePlan.vpo,
        adultsCount: 2,
        childrenUnder3Count: 1,
        reservationCode: ' KL-1 ',
      );
      expect(r.toJson(), {
        'guestName': 'Vera',
        'villaId': 'v1',
        'checkIn': '2026-12-20',
        'checkOut': '2026-12-24',
        'ratePlan': 'VPO',
        'adultsCount': 2,
        'childrenUnder3Count': 1,
        'reservationCode': 'KL-1',
      });
    });

    test('stay detail reads the package with remaining units', () {
      final detail = StayDetail.fromJson({
        'id': 's1',
        'ratePlan': 'VPO',
        'adultsCount': 2,
        'childrenUnder3Count': 1,
        'reservationCode': 'KL-1',
        'packageEntitlements': [
          {
            'serviceId': 'yacht',
            'includedQuantity': 1,
            'usedQuantity': 1,
            'remainingQuantity': 0,
            'choiceGroup': null,
          },
          {
            'serviceId': 'golf',
            'includedQuantity': 2,
            'usedQuantity': 0,
            'remainingQuantity': 2,
            'choiceGroup': 'BESPOKE_CHOICE',
          },
        ],
      });
      expect(detail.ratePlan, RatePlan.vpo);
      expect(detail.adultsCount, 2);
      expect(detail.reservationCode, 'KL-1');
      expect(
          detail.packageEntitlements.map((e) => e.remainingQuantity), [0, 2]);
      expect(detail.packageEntitlements.last.choiceGroup, 'BESPOKE_CHOICE');
      expect(StayDetail.fromJson({'id': 's2'}).ratePlan, RatePlan.standard);
    });

    test('patch sends only the changed package fields', () {
      expect(
          const ReservationPatch(ratePlan: RatePlan.vpo, adultsCount: 3)
              .toJson(),
          {'ratePlan': 'VPO', 'adultsCount': 3});
    });
  });

  group('service package inclusions', () {
    test('round-trip through the draft and the PATCH body', () {
      final service = AdminService.fromJson({
        'id': 's1',
        'kind': 'EXPERIENCE',
        'section': 'EXPERIENCES',
        'usageType': 'BOOKING',
        'packageInclusions': [
          {
            'ratePlan': 'VPO',
            'quantity': 2,
            'perNight': false,
            'choiceGroup': 'BESPOKE_CHOICE',
            'choiceOption': 'GOLF',
            'itemId': null,
          },
        ],
      });
      final inclusion = service.packageInclusions.single;
      expect(inclusion.ratePlan, RatePlan.vpo);
      expect(inclusion.quantity, 2);
      expect(service.toPatchJson()['packageInclusions'], [
        {
          'ratePlan': 'VPO',
          'quantity': 2,
          'perNight': false,
          'choiceGroup': 'BESPOKE_CHOICE',
          'choiceOption': 'GOLF',
          'itemId': null,
        },
      ]);
      expect(AdminService.parse(service.toDraftJson()).packageInclusions,
          hasLength(1));
    });
  });
}
