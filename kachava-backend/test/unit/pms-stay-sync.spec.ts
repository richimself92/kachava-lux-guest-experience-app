import { toPmsReservation } from '../../src/domain/pms/cloudbeds-mapping';
import { PmsReservation } from '../../src/domain/pms/pms.models';
import { planStaySync } from '../../src/domain/pms/pms-stay-sync';
import { StayAggregate } from '../../src/domain/models/domain.models';
import { PackageEntitlement } from '../../src/domain/stays/package-entitlements';
import { cloudbedsReservation } from '../support/cloudbeds-fixtures';
import { stayFixture } from '../support/stay-fixtures';

const AT = '2026-11-25T12:00:00.000Z';
const LINK = { provider: 'CLOUDBEDS' as const, reservationId: 'CB-1001', syncedAt: '2026-11-20T00:00:00.000Z', conflict: null };

function linkedStay(overrides: Partial<StayAggregate> = {}): StayAggregate {
  return stayFixture({ pms: { ...LINK }, ...overrides });
}

function entitlement(overrides: Partial<PackageEntitlement> = {}): PackageEntitlement {
  return { serviceId: 'svc-breakfast', itemId: null, includedQuantity: 4, usedQuantity: 0, choiceGroup: null, choiceOption: null, ...overrides };
}

function reservation(overrides: Parameters<typeof cloudbedsReservation>[0] = {}): PmsReservation {
  return toPmsReservation(cloudbedsReservation(overrides), { syncedAt: AT, stayId: 'stay-test-1' });
}

describe('planStaySync (Cloudbeds wins for dates, guest data, cancellation)', () => {
  it('test_openReservation_appliesGuestDataCountsAndDates', () => {
    const plan = planStaySync(linkedStay(), reservation(), { at: AT, datesOverlap: false });

    expect(plan.outcome).toBe('UPDATED');
    expect(plan.next).toMatchObject({
      guestsCount: 2, checkInDate: '2026-12-10', checkOutDate: '2026-12-14', nights: 4,
      stayDatesLabel: '2026-12-10 – 2026-12-14', checkInTimestamp: '2026-12-10T00:00:00.000Z',
      guestProfile: { name: 'Lucia Ferrer', lastNameNormalized: 'ferrer', email: 'lucia@example.com', phone: '+34 600 000 000' },
      pms: { ...LINK, syncedAt: AT, conflict: null, party: { adults: 2, children: 1 }, childrenToConfirm: 1 },
      updatedAt: AT,
    });
    expect(plan.raiseConflictAlert).toBe(false);
  });

  it('test_cloudbedsChildren_areNotAssumedUnder3_andWaitForTheResortHost', () => {
    const plan = planStaySync(linkedStay({ adultsCount: 1, childrenUnder3Count: 1 }), reservation(), { at: AT, datesOverlap: false });

    expect(plan.next).toMatchObject({ adultsCount: 2, childrenUnder3Count: 0, guestsCount: 2 });
    expect(plan.next?.pms).toMatchObject({ childrenToConfirm: 1, party: { adults: 2, children: 1 } });
    expect(plan.raisePartyAlert).toBe(true);
  });

  it('test_sameCloudbedsParty_keepsTheSplitTheResortHostConfirmed', () => {
    const confirmed = linkedStay({
      adultsCount: 3, childrenUnder3Count: 0, guestsCount: 3,
      pms: { ...LINK, party: { adults: 2, children: 1 }, childrenToConfirm: 0 },
    });

    const plan = planStaySync(confirmed, reservation(), { at: AT, datesOverlap: false });

    expect(plan.next).toMatchObject({ adultsCount: 3, childrenUnder3Count: 0, guestsCount: 3 });
    expect(plan.next?.pms?.childrenToConfirm).toBe(0);
    expect(plan.raisePartyAlert).toBe(false);
  });

  it('test_cloudbedsPartyChanged_asksAgain_butAlertsOnlyWhenNothingWasPending', () => {
    const pending = linkedStay({ pms: { ...LINK, party: { adults: 2, children: 2 }, childrenToConfirm: 2 } });

    const plan = planStaySync(pending, reservation(), { at: AT, datesOverlap: false });

    expect(plan.next?.pms).toMatchObject({ childrenToConfirm: 1, party: { adults: 2, children: 1 } });
    expect(plan.raisePartyAlert).toBe(false);
  });

  it('test_noCloudbedsChildren_needsNoConfirmation', () => {
    const plan = planStaySync(linkedStay(), reservation({ children: '0' }), { at: AT, datesOverlap: false });

    expect(plan.next?.pms?.childrenToConfirm).toBe(0);
    expect(plan.raisePartyAlert).toBe(false);
  });

  it('test_keepsKachavaOwnedFields_villaCelebrationNotesAndLink', () => {
    const stay = linkedStay({ internalNotes: 'VIP', villaId: 'villa-a' });
    stay.guestProfile.celebration = 'Honeymoon';

    const { next } = planStaySync(stay, reservation(), { at: AT, datesOverlap: false });

    expect(next).toMatchObject({ internalNotes: 'VIP', villaId: 'villa-a', guestTokenUuid: stay.guestTokenUuid });
    expect(next?.guestProfile.celebration).toBe('Honeymoon');
  });

  it('test_missingEmailOrPhoneInCloudbeds_keepsTheStoredValue', () => {
    const stay = linkedStay();
    stay.guestProfile.email = 'kept@example.com';

    const { next } = planStaySync(stay, reservation({ guestList: {} }), { at: AT, datesOverlap: false });

    expect(next?.guestProfile.email).toBe('kept@example.com');
  });

  it('test_zeroGuests_countsAtLeastOne', () => {
    const { next } = planStaySync(linkedStay(), reservation({ adults: '0', children: '0' }), { at: AT, datesOverlap: false });

    expect(next?.guestsCount).toBe(1);
  });

  it('test_newDatesOverlap_keepsDatesAndRaisesConflictOnce', () => {
    const first = planStaySync(linkedStay(), reservation(), { at: AT, datesOverlap: true });
    const again = planStaySync(first.next as StayAggregate, reservation(), { at: AT, datesOverlap: true });

    expect(first.outcome).toBe('CONFLICT');
    expect(first.next).toMatchObject({ checkInDate: '2026-12-01', checkOutDate: '2026-12-05', guestsCount: 2 });
    expect(first.next?.pms?.conflict).toBe('DATES_OVERLAP');
    expect(first.raiseConflictAlert).toBe(true);
    expect(again.outcome).toBe('CONFLICT');
    expect(again.raiseConflictAlert).toBe(false);
  });

  it('test_conflictClearsWhenDatesFitAgain', () => {
    const stay = linkedStay({ pms: { ...LINK, conflict: 'DATES_OVERLAP' } });

    const plan = planStaySync(stay, reservation(), { at: AT, datesOverlap: false });

    expect(plan.outcome).toBe('UPDATED');
    expect(plan.next?.pms?.conflict).toBeNull();
  });

  it('test_nightsChange_rebuildsEntitlementsKeepingWhatWasUsed', () => {
    const stay = linkedStay({ ratePlan: 'VPO', packageEntitlements: [entitlement({ includedQuantity: 4, usedQuantity: 1 })] });
    const fresh = [entitlement({ includedQuantity: 6 })];

    const plan = planStaySync(stay, { ...reservation({ endDate: '2026-12-16' }), ratePlan: 'VPO' }, { at: AT, datesOverlap: false, packageEntitlements: fresh });

    expect(plan.outcome).toBe('UPDATED');
    expect(plan.next).toMatchObject({ nights: 6 });
    expect(plan.next?.packageEntitlements).toEqual([entitlement({ includedQuantity: 6, usedQuantity: 1 })]);
  });

  it('test_newDatesOverlap_keepsTheOldEntitlements', () => {
    const kept = [entitlement({ includedQuantity: 4, usedQuantity: 1 })];
    const stay = linkedStay({ ratePlan: 'VPO', packageEntitlements: kept });

    const plan = planStaySync(stay, { ...reservation({ endDate: '2026-12-16' }), ratePlan: 'VPO' }, {
      at: AT, datesOverlap: true, packageEntitlements: [entitlement({ includedQuantity: 6 })],
    });

    expect(plan.next?.packageEntitlements).toEqual(kept);
  });

  it('test_noFreshEntitlements_leavesTheStoredOnes', () => {
    const kept = [entitlement({ includedQuantity: 4, usedQuantity: 1 })];

    const plan = planStaySync(linkedStay({ packageEntitlements: kept }), reservation({ endDate: '2026-12-16' }), { at: AT, datesOverlap: false });

    expect(plan.next?.packageEntitlements).toEqual(kept);
  });

  it('test_ratePlanChangedInCloudbeds_followsIt_andRebuildsEntitlements', () => {
    const stay = linkedStay({ ratePlan: 'STANDARD', packageEntitlements: [entitlement({ serviceId: 'svc-std', usedQuantity: 1 })] });
    const synced = planStaySync(stay, reservation(), { at: AT, datesOverlap: false }).next as StayAggregate;
    const fresh = [entitlement({ serviceId: 'svc-yacht', includedQuantity: 1 })];

    const plan = planStaySync(synced, { ...reservation(), ratePlan: 'VPO' }, { at: AT, datesOverlap: false, packageEntitlements: fresh });

    expect(plan.outcome).toBe('UPDATED');
    expect(plan.next?.ratePlan).toBe('VPO');
    expect(plan.next?.packageEntitlements).toEqual(fresh);
  });

  it('test_ratePlanChange_withADatesConflict_stillFollowsThePlan', () => {
    const fresh = [entitlement({ serviceId: 'svc-yacht', includedQuantity: 1 })];

    const plan = planStaySync(linkedStay({ ratePlan: 'STANDARD' }), { ...reservation(), ratePlan: 'VPO' }, {
      at: AT, datesOverlap: true, packageEntitlements: fresh,
    });

    expect(plan.next).toMatchObject({ ratePlan: 'VPO', checkInDate: '2026-12-01', packageEntitlements: fresh });
  });

  it('test_sameData_isUnchangedButRefreshesSyncedAt', () => {
    const synced = planStaySync(linkedStay(), reservation(), { at: AT, datesOverlap: false }).next as StayAggregate;

    const plan = planStaySync(synced, reservation(), { at: '2026-11-26T00:00:00.000Z', datesOverlap: false });

    expect(plan.outcome).toBe('UNCHANGED');
    expect(plan.next?.pms?.syncedAt).toBe('2026-11-26T00:00:00.000Z');
    expect(plan.next?.updatedAt).toBe(AT);
  });

  it('test_newSource_writesTheOriginAndCountsAsUpdated', () => {
    const synced = planStaySync(linkedStay(), reservation(), { at: AT, datesOverlap: false }).next as StayAggregate;

    const plan = planStaySync(synced, reservation({ sourceID: 'ss-949071-1', sourceName: 'Expedia' }), { at: AT, datesOverlap: false });

    expect(plan.outcome).toBe('UPDATED');
    expect(plan.next?.pms?.origin).toEqual({ channel: 'OTA', label: 'Expedia' });
  });

  it('test_sourceMissingInCloudbeds_keepsTheStoredOrigin', () => {
    const origin = { channel: 'WEBSITE' as const, label: 'kachavalux.com' };
    const synced = planStaySync(linkedStay(), reservation(), { at: AT, datesOverlap: false }).next as StayAggregate;
    synced.pms = { ...synced.pms!, origin };

    const plan = planStaySync(synced, reservation(), { at: AT, datesOverlap: false });

    expect(plan.outcome).toBe('UNCHANGED');
    expect(plan.next?.pms?.origin).toEqual(origin);
  });

  it('test_sync_givesTheStayItsReservationSource', () => {
    const ota = planStaySync(linkedStay(), reservation({ sourceID: 'ss-1', sourceName: 'Airbnb' }), { at: AT, datesOverlap: false });
    expect(ota.next?.source).toEqual({ source: 'OTA', otaChannel: 'AIRBNB', agencyName: null, needsReview: false, setByStaff: false });

    const unknown = planStaySync(linkedStay(), reservation(), { at: AT, datesOverlap: false });
    expect(unknown.next?.source).toMatchObject({ source: 'DIRECT_STANDARD', needsReview: true });
  });

  it('test_aSourceSetByStaff_isKept_andTheVpoRateStillMovesAnUnsetStay', () => {
    const staff = { source: 'MARKETING_AGENCY' as const, otaChannel: null, agencyName: 'Lux Travel', needsReview: false, setByStaff: true };
    const kept = planStaySync(linkedStay({ source: staff }), reservation({ sourceID: 'ss-1', sourceName: 'Expedia' }), { at: AT, datesOverlap: false });
    expect(kept.next?.source).toEqual(staff);

    const vpo = planStaySync(linkedStay(), { ...reservation(), ratePlan: 'VPO' }, { at: AT, datesOverlap: false });
    expect(vpo.next).toMatchObject({ ratePlan: 'VPO', source: { source: 'DIRECT_VPO' } });
  });

  it('test_canceledPreArrival_cancelsWithCloudbedsReason', () => {
    const plan = planStaySync(linkedStay(), reservation({ status: 'canceled' }), { at: AT, datesOverlap: false });

    expect(plan.outcome).toBe('CANCELLED');
    expect(plan.next).toMatchObject({ status: 'CANCELLED', cancellationReason: 'Cancelled in Cloudbeds' });
    expect(plan.next?.statusHistory?.at(-1)).toMatchObject({ from: 'PRE_ARRIVAL', to: 'CANCELLED', by: 'Cloudbeds' });
  });

  it.each(['PRE_ARRIVAL', 'ACTIVE_STAY'] as const)('test_canceled_%s_stillRecordsTheOrigin', (status) => {
    const raw = { status: 'canceled', sourceID: 'ss-949071-1', sourceName: 'Expedia' };

    const plan = planStaySync(linkedStay({ status }), reservation(raw), { at: AT, datesOverlap: false });

    expect(plan.next?.pms?.origin).toEqual({ channel: 'OTA', label: 'Expedia' });
  });

  it.each(['checked_in', 'checked_out'])('test_%s_doesNotChangeKachavaStatus', (status) => {
    const { next } = planStaySync(linkedStay(), reservation({ status }), { at: AT, datesOverlap: false });

    expect(next?.status).toBe('PRE_ARRIVAL');
  });

  it.each(['CHECKED_OUT', 'EXPIRED', 'CANCELLED'] as const)('test_closedStay_%s_isNeverModified', (status) => {
    const plan = planStaySync(linkedStay({ status }), reservation({ status: 'canceled' }), { at: AT, datesOverlap: false });

    expect(plan).toEqual({ outcome: 'UNCHANGED', next: null, raiseConflictAlert: false });
  });

  it('test_canceledWhileInHouse_isLeftForStaff', () => {
    const plan = planStaySync(linkedStay({ status: 'ACTIVE_STAY' }), reservation({ status: 'canceled' }), {
      at: AT, datesOverlap: false,
    });

    expect(plan.outcome).toBe('UNCHANGED');
    expect(plan.next?.status).toBe('ACTIVE_STAY');
  });

  it('test_emailSetByStaff_isKept_whileNameAndPhoneFollowCloudbeds', () => {
    const stay = linkedStay();
    stay.guestProfile = { ...stay.guestProfile, email: 'real@test.local', emailSetByStaff: true };

    const plan = planStaySync(stay, reservation(), { at: AT, datesOverlap: false });

    expect(plan.next?.guestProfile).toMatchObject({
      name: 'Lucia Ferrer', phone: '+34 600 000 000', email: 'real@test.local', emailSetByStaff: true,
    });
  });

  it('test_guestCountry_isStoredOnThePmsLink_andKeptWhenCloudbedsStopsSendingIt', () => {
    const guestList = { '76': { guestEmail: 'lucia@example.com', isMainGuest: true, guestCountry: 'MX' } };
    const first = planStaySync(linkedStay(), reservation({ guestList }), { at: AT, datesOverlap: false });

    expect(first.next?.pms?.guestCountry).toBe('MX');
    expect(planStaySync(first.next!, reservation(), { at: AT, datesOverlap: false }).next?.pms?.guestCountry).toBe('MX');
  });

  it('test_notConfirmed_followsCloudbeds_andOlderStaysAreNotTouched', () => {
    const waiting = planStaySync(linkedStay(), reservation({ status: 'not_confirmed' }), { at: AT, datesOverlap: false });
    const confirmed = planStaySync(waiting.next!, reservation(), { at: AT, datesOverlap: false });

    expect(waiting.next?.pms?.notConfirmed).toBe(true);
    expect([confirmed.outcome, confirmed.next?.pms?.notConfirmed]).toEqual(['UPDATED', false]);
    const older = structuredClone(confirmed.next!);
    delete older.pms!.notConfirmed;
    expect(planStaySync(older, reservation(), { at: AT, datesOverlap: false }).outcome).toBe('UNCHANGED');
  });
});
