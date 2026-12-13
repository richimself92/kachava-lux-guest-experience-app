import { plainToInstance } from 'class-transformer';
import { validateSync } from 'class-validator';
import { assembleNewItem, assembleNewService, DeepPartial } from '../../src/domain/catalog/catalog-assembly';
import { assertValidService } from '../../src/domain/catalog/catalog-rules';
import { CatalogItem, CatalogService } from '../../src/domain/catalog/catalog.models';
import { assertValidItem } from '../../src/domain/catalog/item-rules';
import { Villa } from '../../src/domain/models/resort-config.models';
import { CreateItemDto } from '../../src/modules/catalog/dto/item.dto';
import { CreateServiceDto } from '../../src/modules/catalog/dto/service.dto';
import { UpdateSettingsDto } from '../../src/modules/settings/settings.dto';
import { PortalContentInput } from '../../src/domain/portal/portal-content';
import { withServiceRefs } from '../../src/provisioning/branding-portal-refs';
import { ServiceRefs } from '../../src/provisioning/branding-catalog-step';
import { CreateVillaDto, VillaWifiDto } from '../../src/modules/villas/villa.dto';
import { BRANDING_SERVICES } from '../../src/provisioning/branding/services.data';
import { BRANDING_SETTINGS } from '../../src/provisioning/branding/settings.data';
import { BRANDING_VILLAS, parseVillaWifi } from '../../src/provisioning/branding/villas.data';
import * as fs from 'fs';
import * as path from 'path';
import {
  matchService,
  parseProvisionArgs,
  planVillas,
  planVillaWifi,
} from '../../src/provisioning/branding-plan';

const AUDIT = { createdAt: 'x', createdBy: 'x', updatedAt: 'x', updatedBy: 'x' };
const errorsOf = (cls: new () => object, plain: object) =>
  validateSync(plainToInstance(cls, plain) as object, { whitelist: true, forbidNonWhitelisted: true });
const byKey = (key: string) => {
  const found = BRANDING_SERVICES.find((s) => s.key === key);
  if (!found) throw new Error(`no service ${key}`);
  return found;
};

describe('Branding data: villas', () => {
  it('test_eightOfficialVillas_101to108_inTheThreeCloudbedsCategories', () => {
    expect(BRANDING_VILLAS.map((v) => [v.name, v.category])).toEqual([
      ['Villa 101', 'Villa K’uhul — Divine'], ['Villa 102', 'Villa K’uhul — Divine'],
      ['Villa 103', 'Villa Náay — Dream'], ['Villa 104', 'Villa Náay — Dream'],
      ['Villa 105', 'Villa Náay — Dream'], ['Villa 106', 'Villa Náay — Dream'],
      ['Villa 107', 'Villa Ka’an — Heaven'], ['Villa 108', 'Villa Ka’an — Heaven'],
    ]);
  });

  it('test_everyVilla_isAThreeBedroomResidence_for6AdultsAnd2Infants', () => {
    for (const v of BRANDING_VILLAS) {
      expect(v).toMatchObject({ bedrooms: 3, maxAdults: 6, maxChildrenUnder3: 2, capacity: 8, bathrooms: 3.5, areaSqFt: 2560 });
    }
  });

  it.each(BRANDING_VILLAS.map((v) => [v.name, v] as const))('test_villa_%s_passesTheAdminDto', (_name, villa) => {
    expect(errorsOf(CreateVillaDto, villa)).toEqual([]);
    expect(villa.highlights?.en && villa.highlights.es).toBeTruthy();
  });
});

/** Every provisioned service with an id and a cover (as after a full apply). */
const coveredRefs = (without: string[] = []): ServiceRefs =>
  new Map(BRANDING_SERVICES.map((s) => [s.key, {
    id: `id-${s.key}`,
    cover: without.includes(s.key) ? null : { storagePath: `catalog/branding/services/${s.key}/c.jpg`, alt: { en: 'a', es: 'a' }, usageRightsConfirmed: false },
  }]));

const WELCOME_KEYS = ['airport-luxury', 'yacht', 'golf', 'massage-relaxing', 'breakfast', 'fire-and-gather'];
const words = (text: string) => text.trim().split(/\s+/).length;

describe('Branding data: villa Wi-Fi (kept out of the source code)', () => {
  const file = { 'Villa 101': { ssid: 'Villa_101', password: 'secret-101' }, 'Villa 108': { ssid: 'Villa_108', password: 'secret-108' } };

  it('test_noWifiPassword_isWrittenInTheVillaData', () => {
    const source = fs.readFileSync(path.join(__dirname, '../../src/provisioning/branding/villas.data.ts'), 'utf8');
    expect(source).not.toMatch(/password\s*:\s*[`'"]/i);
    expect(source).not.toMatch(/Kachavalux\d/);
  });

  it('test_parseVillaWifi_readsTheLocalFile', () => {
    expect(parseVillaWifi(file)).toEqual(file);
  });

  it.each([
    [{ 'Villa 101': { ssid: 'Villa_101' } }],
    [{ 'Villa 101': { ssid: '', password: 'x' } }],
    [{ 'Villa 999': { ssid: 'Villa_999', password: 'x' } }],
    [['Villa 101']],
  ])('test_parseVillaWifi_rejects_%j', (bad) => {
    expect(() => parseVillaWifi(bad)).toThrow(/villa Wi-Fi/i);
  });
});

describe('Branding data: welcome modal', () => {
  const modal = () => BRANDING_SETTINGS.portalContent!.welcomeModal!;

  it('test_welcomeModal_isEnabled_withABilingualStory', () => {
    expect(modal().enabled).toBe(true);
    expect(modal().eyebrow).toEqual({ en: 'MORE THAN A STAY', es: 'MÁS QUE UNA ESTANCIA' });
    expect(modal().headline?.en).toBe('Welcome to Kachava Lux, {firstName}');
    expect(modal().headline?.es).toBe('Te damos la bienvenida a Kachava Lux, {firstName}');
    expect(modal().story?.en && modal().story?.es).toBeTruthy();
  });

  it('test_welcomeStory_isTheOwnersRivieraMayaCopy', () => {
    expect(modal().story).toEqual({
      en: 'Your private villa in the Riviera Maya jungle is only the beginning. From the moment you land until your last sunset, our team curates every detail around you.',
      es: 'Tu villa privada en la selva de la Riviera Maya es solo el comienzo. Desde que aterrizas hasta tu último atardecer, nuestro equipo cuida cada detalle a tu medida.',
    });
  });

  it('test_homeHeroTitle_isTheSameGreetingAsTheModalHeadline', () => {
    expect(BRANDING_SETTINGS.portalContent!.welcomeTitle).toEqual(modal().headline);
  });

  it('test_welcomeModal_sixServiceSlides_inOrder_withShortCaptions', () => {
    const slides = modal().slides!;
    expect(slides.map((s) => s.targetServiceId)).toEqual(WELCOME_KEYS);
    for (const slide of slides) {
      for (const lang of ['en', 'es'] as const) {
        expect(slide.title?.[lang]).toBeTruthy();
        expect(words(slide.subtitle![lang]!)).toBeGreaterThanOrEqual(6);
        expect(words(slide.subtitle![lang]!)).toBeLessThanOrEqual(10);
      }
    }
  });

  it('test_withServiceRefs_welcomeSlides_takeTheServiceIdAndCover', () => {
    const { content, welcome } = withServiceRefs(BRANDING_SETTINGS.portalContent as PortalContentInput, coveredRefs());
    const slides = content.welcomeModal!.slides!;
    expect(slides.map((s) => s.targetServiceId)).toEqual(WELCOME_KEYS.map((k) => `id-${k}`));
    expect(slides[2].imageUrlOrPath).toBe('catalog/branding/services/golf/c.jpg');
    expect(welcome).toEqual({ shown: WELCOME_KEYS, hidden: [] });
  });

  it('test_withServiceRefs_welcomeSlideWithoutACover_isHidden_notReplaced', () => {
    const refs = coveredRefs(['golf', 'massage-relaxing']);
    const { content, welcome } = withServiceRefs(BRANDING_SETTINGS.portalContent as PortalContentInput, refs);
    expect(content.welcomeModal!.slides!.map((s) => s.id)).not.toContain('golf');
    expect(welcome.hidden).toEqual(['golf', 'massage-relaxing']);
    expect(content.welcomeModal!.slides).toHaveLength(4);
  });
});

describe('Branding data: settings', () => {
  it('test_settings_passTheAdminDto_withCheckInAndPolicies', () => {
    // What the provisioner writes: slide keys swapped for service ids and covers.
    const written = withServiceRefs(BRANDING_SETTINGS.portalContent as PortalContentInput, coveredRefs()).content;
    expect(errorsOf(UpdateSettingsDto, { ...BRANDING_SETTINGS, portalContent: written })).toEqual([]);
    expect(BRANDING_SETTINGS).toMatchObject({
      checkInTime: '15:00', checkOutTime: '11:00', timeZone: 'America/Cancun', checkInDaysBeforeArrival: 2,
      autoCheckInRequiresCleanVilla: true, allowGuestIdUpload: true, requireReleaseWaiver: true,
      stayPolicies: {
        quietHoursStart: '23:00', quietHoursEnd: '07:00', maxPets: 2, petsMaxCombinedLbs: 20, smokingAllowed: false,
        securityDepositUsdPerNight: 300, securityDepositMaxNights: 4, serviceFeePercent: 5, vatPercent: 16,
        lodgingTaxPercent: 3, sanitationFeeUsdPerPerson: 4,
      },
    });
    expect(BRANDING_SETTINGS.airports?.map((a) => a.code)).toEqual(['CUN', 'TQO']);
  });

  it('test_portalContent_isBilingual_withMapContactAndFiveSlides', () => {
    const portal = BRANDING_SETTINGS.portalContent!;
    for (const field of ['welcomeTitle', 'checkInInstructions', 'villaInformation', 'houseRules'] as const) {
      expect(portal[field]?.en && portal[field]?.es).toBeTruthy();
    }
    expect(portal.mapDirections?.coordinatesLabel).toBe('Bosque Tulum · 20° N / 87° W');
    expect(portal.contactAndSocials).toMatchObject({
      messagingPhone: '+1 (786) 398-6900', reservationsEmail: 'reservations@kachavalux.com',
      instagram: 'https://www.instagram.com/kachavalux_/', facebook: 'https://www.facebook.com/kachavalux/',
      // Not confirmed by the owner yet: staff add them in Settings → Guest portal.
      tiktok: '', spotify: '',
    });
    expect(portal.featuredSlides?.map((s) => s.targetServiceId)).toEqual([
      'yacht', 'fire-and-gather', 'massage-relaxing', 'beach-club', 'golf',
    ]);
    expect(BRANDING_SETTINGS.releaseWaiverText?.en && BRANDING_SETTINGS.releaseWaiverText?.es).toBeTruthy();
  });
});

describe('Branding data: service catalog', () => {
  it.each(BRANDING_SERVICES.map((s) => [s.key, s] as const))(
    'test_service_%s_passesTheAdminRules',
    (_key, entry) => {
      expect(errorsOf(CreateServiceDto, entry.service)).toEqual([]);
      const service = assembleNewService(
        { ...entry.service, status: 'DISABLED' } as DeepPartial<CatalogService> & CreateServiceDto, 'svc', AUDIT,
      );
      expect(() => assertValidService(service)).not.toThrow();
      expect(entry.service.name.en && entry.service.name.es).toBeTruthy();
      expect(entry.service.shortDescription?.en && entry.service.shortDescription?.es).toBeTruthy();
      for (const item of entry.items) {
        expect(errorsOf(CreateItemDto, item)).toEqual([]);
        expect(() => assertValidItem(assembleNewItem(item as DeepPartial<CatalogItem>, 'svc', 'i', AUDIT))).not.toThrow();
      }
    },
  );

  it('test_keysAndSkus_areUnique', () => {
    const keys = BRANDING_SERVICES.map((s) => s.key);
    expect(new Set(keys).size).toBe(keys.length);
    const skus = BRANDING_SERVICES.flatMap((s) => s.items.map((i) => i.sku));
    expect(new Set(skus).size).toBe(skus.length);
  });

  it('test_sections_coverTheMasterBranding', () => {
    const inSection = (section: string) => BRANDING_SERVICES.filter((s) => s.service.section === section).length;
    expect(inSection('TRANSPORTATION')).toBe(3);
    expect(inSection('IN_VILLA')).toBeGreaterThanOrEqual(7);
    expect(inSection('DINING')).toBe(5);
    expect(inSection('WELLNESS')).toBeGreaterThanOrEqual(7);
    expect(inSection('EXPERIENCES')).toBeGreaterThanOrEqual(11);
  });

  it('test_gym_isIncludedForEveryStay_andItsOpeningIsARequestToTheResortHost', () => {
    const gym = byKey('boutique-gym').service;
    expect(gym).toMatchObject({ section: 'WELLNESS', pricing: { mode: 'INCLUDED', chargeToFolio: false } });
    const opening = byKey('gym-opening').service;
    expect(opening).toMatchObject({
      section: 'WELLNESS', usageType: 'BOOKING', pricing: { mode: 'INCLUDED' },
      guestForm: { date: true, time: true },
      operation: { responsibleDepartment: 'CONCIERGE', requiresConfirmation: true },
    });
    expect(gym.name.es && opening.name.es).toBeTruthy();
  });

  it('test_noLocalTransportation_isComplimentary', () => {
    const local = byKey('local-transportation');
    expect(local.service.pricing.mode).toBe('ON_REQUEST');
    expect(local.service.packageInclusions ?? []).toEqual([]);
  });

  it('test_airportTransfers_standardAndLuxuryInclusions', () => {
    expect(byKey('airport-standard').service.packageInclusions).toEqual([
      expect.objectContaining({ ratePlan: 'STANDARD', quantity: 1 }),
    ]);
    expect(byKey('airport-luxury').service.packageInclusions).toEqual([
      expect.objectContaining({ ratePlan: 'VPO', quantity: 1 }),
    ]);
    expect(byKey('airport-standard').service.usageType).toBe('TRIP');
  });

  it('test_coreSixMassages_145and195_vpoTwoSixtyMinutesAsMassageChoice', () => {
    const massages = BRANDING_SERVICES.filter((s) => s.key.startsWith('massage-'));
    expect(massages.map((m) => m.service.name.en)).toEqual([
      'Deep Tissue', 'Holistic', 'Relaxing', 'Thai', 'Maya', 'Lymphatic',
    ]);
    for (const m of massages) {
      expect(m.items.map((i) => [i.priceUSD, i.name.en])).toEqual([[145, '60 min'], [195, '90 min']]);
      expect(m.service.availability?.minLeadHours).toBe(24);
      expect(m.service.packageInclusions).toEqual([
        { ratePlan: 'VPO', quantity: 2, perNight: false, choiceGroup: 'BESPOKE_CHOICE', choiceOption: 'MASSAGE', itemId: null },
      ]);
      expect(m.inclusionItemSku).toBe(m.items[0].sku);
    }
  });

  it('test_breakfastMenu_the14OfficialDishes_inMenuOrder_bilingual_byCategory', () => {
    const dishes = byKey('breakfast').items;
    expect(dishes.map((d) => d.name.en)).toEqual([
      'Tropical Garden', 'Chia · Coconut & Cacao', 'Jungle Açaí', 'Kachava Bakery Basket',
      'Mexican Vanilla Croissant', 'Kachava Chilaquiles · Huevo', 'Kachava Chilaquiles · Pollo',
      'Motuleños of the Peninsula', 'Maya Garden Omelette', 'Eggs Your Way',
      'Avocado Toast · Pepita & Hoja Santa', 'Yucatán Benedict', 'French Toast · Coconut & Vanilla', 'Cacao Waffle',
    ]);
    expect(dishes.map((d) => d.order)).toEqual(dishes.map((_, i) => i + 1));
    expect([...new Set(dishes.map((d) => d.category))]).toEqual([
      'Fresh & Bowls', 'Bakery', 'Eggs & Yucatecan Signatures', 'Sweet Griddle',
    ]);
    for (const dish of dishes) {
      expect(dish.sku).toMatch(/^BREAKFAST-[A-Z-]+$/);
      expect(dish.name.es.trim() && dish.description?.en?.trim() && dish.description?.es?.trim()).toBeTruthy();
    }
  });

  it('test_breakfastDishes_inventNoPrice_soStaffPricesAreKept_andStandardStaysPay', () => {
    const breakfast = byKey('breakfast');
    expect(breakfast.items.every((d) => !('priceUSD' in d))).toBe(true);
    expect(breakfast.service.pricing).toMatchObject({ chargeToFolio: true });
    expect(breakfast.service.pricing.mode).not.toBe('INCLUDED');
  });

  it('test_vpoInclusions_breakfastYachtGrillGolf_andBeachClubIncluded', () => {
    expect(byKey('breakfast').service.packageInclusions).toEqual([
      expect.objectContaining({ ratePlan: 'VPO', quantity: 1, perNight: true }),
    ]);
    expect(byKey('fire-and-gather').service.packageInclusions).toEqual([
      expect.objectContaining({ ratePlan: 'VPO', quantity: 1, perNight: false }),
    ]);
    expect(byKey('yacht').service.packageInclusions).toEqual([expect.objectContaining({ ratePlan: 'VPO', quantity: 1 })]);
    expect(byKey('golf').service.packageInclusions).toEqual([
      expect.objectContaining({ ratePlan: 'VPO', quantity: 2, choiceGroup: 'BESPOKE_CHOICE', choiceOption: 'GOLF' }),
    ]);
    expect(byKey('beach-club').service.pricing.mode).toBe('INCLUDED');
    // Fire & Gather is an EXPERIENCE (the kind of a service cannot change) listed under Dining.
    expect(byKey('fire-and-gather').service).toMatchObject({ kind: 'EXPERIENCE', section: 'DINING' });
  });

  it('test_whaleShark_staysDisabledUntilConfirmed', () => {
    expect(byKey('whale-shark').forceDisabled).toBe(true);
  });
});

describe('Branding plan', () => {
  const villa = (name: string, category: string, extra: Partial<Villa> = {}): Villa =>
    ({ villaId: name, name, category, capacity: 8, ...extra }) as Villa;

  it('test_planVillas_theOldLayout_movesEveryVillaToItsOfficialCategory_byNumber', () => {
    const existing = [
      villa('Villa 101', 'Ka’an VIP', { bedrooms: 2, maxAdults: 4, capacity: 6 }),
      ...['104', '107'].map((n) => villa(`Villa ${n}`, "Ka'an")),
      ...['102', '105', '108'].map((n) => villa(`Villa ${n}`, 'Kuhul')),
      ...['103', '106'].map((n) => villa(`Villa ${n}`, 'Náay')),
    ];
    const plan = planVillas(existing, BRANDING_VILLAS);
    const moved = Object.fromEntries(plan.updates.map((u) => [u.villa.name, u.spec.category]));
    expect(moved).toEqual({
      'Villa 101': 'Villa K’uhul — Divine', 'Villa 102': 'Villa K’uhul — Divine',
      'Villa 103': 'Villa Náay — Dream', 'Villa 104': 'Villa Náay — Dream',
      'Villa 105': 'Villa Náay — Dream', 'Villa 106': 'Villa Náay — Dream',
      'Villa 107': 'Villa Ka’an — Heaven', 'Villa 108': 'Villa Ka’an — Heaven',
    });
    expect(plan.updates.find((u) => u.villa.name === 'Villa 101')?.fields).toEqual(
      expect.arrayContaining(['category', 'bedrooms', 'maxAdults', 'capacity']),
    );
    expect([plan.creates, plan.conflicts, plan.missing]).toEqual([[], [], []]);
  });

  it('test_planVillas_matchesNamesWithAnySpacingOrCase', () => {
    const plan = planVillas([villa(' villa  105 ', 'Villa Náay — Dream')], BRANDING_VILLAS);
    expect(plan.updates.map((u) => u.spec.name).concat(plan.unchanged.map((v) => v.name))).toEqual(['Villa 105']);
  });

  it('test_planVillas_missingVillas_areCreated_whenNothingIsLeftOver', () => {
    const plan = planVillas([villa('Villa 101', 'Kuhul'), villa('Villa 102', 'Kuhul')], BRANDING_VILLAS);
    expect(plan.creates.map((c) => c.name)).toEqual(['Villa 103', 'Villa 104', 'Villa 105', 'Villa 106', 'Villa 107', 'Villa 108']);
    expect(plan.conflicts).toEqual([]);
  });

  it('test_planVillas_anUnknownVilla_isAConflict_andNothingIsCreated', () => {
    const plan = planVillas([villa('Villa 101', 'Kuhul'), villa('Villa Selva', 'Jungle')], BRANDING_VILLAS);
    expect(plan.conflicts.map((c) => c.name)).toEqual(['Villa Selva']);
    expect(plan.creates).toEqual([]);
    expect(plan.missing.map((m) => m.name)).toEqual(['Villa 102', 'Villa 103', 'Villa 104', 'Villa 105', 'Villa 106', 'Villa 107', 'Villa 108']);
  });

  it('test_planVillaWifi_setsTheGivenWifi_byVillaName_only', () => {
    const table = {
      'Villa 104': { ssid: 'Villa_104', password: 'pw-104' },
      'Villa 105': { ssid: 'Villa_105', password: 'pw-105' },
      'Villa 106': { ssid: 'Villa_106', password: 'pw-106' },
    };
    const existing = [
      villa('Villa 104', 'Náay', { wifi: { ssid: 'Villa 104', password: '12345678' } }),
      villa(' villa  105 ', 'Náay', { wifi: { ssid: 'x', password: 'y' } }),
      villa('Villa 106', 'Náay', { wifi: { ssid: 'Villa_106', password: 'pw-106' } }),
      villa('Villa Selva', 'Jungle', { wifi: { ssid: 'Kachava-selva', password: 'lux-selva-2026' } }),
    ];
    expect(planVillaWifi(existing, table).map((u) => [u.villa.villaId, u.wifi])).toEqual([
      ['Villa 104', { ssid: 'Villa_104', password: 'pw-104' }],
      [' villa  105 ', { ssid: 'Villa_105', password: 'pw-105' }],
    ]);
  });

  it('test_planVillas_sameTextsInAnotherKeyOrder_areUnchanged', () => {
    const spec = BRANDING_VILLAS[0];
    const stored = villa(spec.name, spec.category, {
      bedrooms: spec.bedrooms, bathrooms: spec.bathrooms, areaSqFt: spec.areaSqFt, maxAdults: spec.maxAdults,
      maxChildrenUnder3: spec.maxChildrenUnder3, capacity: spec.capacity,
      highlights: { es: spec.highlights.es, en: spec.highlights.en },
    });
    expect(planVillas([stored], [spec]).unchanged.map((v) => v.name)).toEqual([spec.name]);
  });

  it('test_planVillas_upToDateVillas_areUnchanged', () => {
    const existing = BRANDING_VILLAS.map((spec) => villa(spec.name, spec.category, {
      bedrooms: spec.bedrooms, bathrooms: spec.bathrooms, areaSqFt: spec.areaSqFt, maxAdults: spec.maxAdults,
      maxChildrenUnder3: spec.maxChildrenUnder3, capacity: spec.capacity, highlights: spec.highlights,
    }));
    const plan = planVillas(existing, BRANDING_VILLAS);
    expect(plan.updates).toEqual([]);
    expect(plan.unchanged).toHaveLength(8);
  });

  it('test_matchService_byCanonicalNameOrAlias', () => {
    const yacht = byKey('yacht');
    const svc = (en: string) => ({ name: { en, es: '' } }) as CatalogService;
    expect(matchService([svc('Kachava Caribe — Private Yacht Experience')], yacht)?.name.en)
      .toBe('Kachava Caribe — Private Yacht Experience');
    expect(matchService([svc(yacht.service.name.en)], yacht)).not.toBeNull();
    expect(matchService([svc('Sunset catamaran')], yacht)).toBeNull();
  });

  it('test_parseArgs_dryRunByDefault_applyIsExplicit_typosFail', () => {
    expect(parseProvisionArgs(['--project', 'demo'])).toMatchObject({ apply: false, project: 'demo' });
    expect(parseProvisionArgs(['--project', 'demo', '--apply'])).toMatchObject({ apply: true });
    expect(() => parseProvisionArgs(['--project', 'demo', '--aply'])).toThrow(/Invalid argument/);
    expect(() => parseProvisionArgs([])).toThrow(/--project/);
    expect(() => parseProvisionArgs(['--project', 'demo', '--dry-run', '--apply'])).toThrow(/either/);
  });

  it('test_parseArgs_photosFolder_isOptional', () => {
    expect(parseProvisionArgs(['--project', 'demo']).photosDir).toBeNull();
    expect(parseProvisionArgs(['--project', 'demo', '--photos', '../bank']).photosDir).toBe('../bank');
    expect(parseProvisionArgs(['--project', 'demo', '--no-photos']).photosDir).toBe(false);
  });

  it('test_parseArgs_wifiFile_isOptional_andNeedsAPath', () => {
    expect(parseProvisionArgs(['--project', 'demo']).wifiFile).toBeNull();
    expect(parseProvisionArgs(['--project', 'demo', '--wifi', '../.local-data/villa-wifi.json']).wifiFile)
      .toBe('../.local-data/villa-wifi.json');
    expect(() => parseProvisionArgs(['--project', 'demo', '--wifi', '--apply'])).toThrow(/Invalid argument --wifi/);
  });

  it('test_parseArgs_photosWithoutAFolder_isRejected_neverSwallowsTheNextFlag', () => {
    expect(() => parseProvisionArgs(['--project', 'demo', '--photos'])).toThrow(/Invalid argument --photos/);
    expect(() => parseProvisionArgs(['--project', 'demo', '--photos', '--apply'])).toThrow(/Invalid argument --photos/);
    expect(() => parseProvisionArgs(['--project', '--apply'])).toThrow(/Invalid argument --project/);
  });
});
