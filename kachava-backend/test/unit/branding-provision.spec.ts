import { plainToInstance } from 'class-transformer';
import { validateSync } from 'class-validator';
import { assembleNewItem, assembleNewService, DeepPartial } from '../../src/domain/catalog/catalog-assembly';
import { assertValidService } from '../../src/domain/catalog/catalog-rules';
import { CatalogItem, CatalogService } from '../../src/domain/catalog/catalog.models';
import { assertValidItem } from '../../src/domain/catalog/item-rules';
import { Villa } from '../../src/domain/models/resort-config.models';
import { PRESTOCKING_CATEGORIES, PRESTOCKING_ITEMS, PRESTOCKING_USD_RATE_MXN } from '../../src/provisioning/branding/prestocking-official.data';
import { AROMA_ITEMS, LUX_BAR_ITEMS, LUX_BAR_MIXERS, PILLOW_ITEMS } from '../../src/provisioning/branding/in-villa-items.data';
import { CreateItemDto } from '../../src/modules/catalog/dto/item.dto';
import { CreateServiceDto } from '../../src/modules/catalog/dto/service.dto';
import { UpdateSettingsDto } from '../../src/modules/settings/settings.dto';
import { PortalContentInput } from '../../src/domain/portal/portal-content';
import { withServiceRefs } from '../../src/provisioning/branding-portal-refs';
import { ServiceRefs } from '../../src/provisioning/branding-catalog-step';
import { CreateVillaDto, VillaWifiDto } from '../../src/modules/villas/villa.dto';
import { BRANDING_SERVICES } from '../../src/provisioning/branding/services.data';
import { BRANDING_SETTINGS } from '../../src/provisioning/branding/settings.data';
import { ITEM_PHOTOS } from '../../src/provisioning/branding/photos.data';
import { BRANDING_VILLA_WIFI, BRANDING_VILLAS } from '../../src/provisioning/branding/villas.data';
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
  it('test_eightAuthoritativeVillas_byCategory', () => {
    const count = (category: string) => BRANDING_VILLAS.filter((v) => v.category === category).length;
    expect(BRANDING_VILLAS).toHaveLength(8);
    expect([count('Ka’an'), count('K’uhul'), count('Náay')]).toEqual([2, 2, 4]);
  });

  it('test_everyVilla_hasThreeBedrooms_for6AdultsAnd2Under3', () => {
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

describe('Branding data: villa Wi-Fi', () => {
  it('test_officialWifi_villa101to108_exactCase', () => {
    expect(BRANDING_VILLA_WIFI).toEqual(Object.fromEntries(
      [101, 102, 103, 104, 105, 106, 107, 108].map((n) => [`Villa ${n}`, { ssid: `Villa_${n}`, password: `Kachavalux${n}` }]),
    ));
  });

  it.each(Object.entries(BRANDING_VILLA_WIFI))('test_wifi_%s_passesTheAdminDto', (_name, wifi) => {
    expect(errorsOf(VillaWifiDto, wifi)).toEqual([]);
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

  it('test_releaseWaiver_isTheOfficialText_inEnglishAndSpanish_byParagraph', () => {
    const waiver = BRANDING_SETTINGS.releaseWaiverText!;
    expect(waiver.en).toMatch(/^I acknowledge that my stay at Kachava Lux Residence & Spa, including the use of private villas/);
    expect(waiver.en).toMatch(/voluntarily accepted this acknowledgment\.$/);
    expect((waiver.en ?? '').split('\n\n')).toHaveLength(7);
    expect((waiver.es ?? '').split('\n\n')).toHaveLength(7);
    expect(waiver.es).toMatch(/^Reconozco que mi estancia en Kachava Lux Residence & Spa/);
    expect(errorsOf(UpdateSettingsDto, { releaseWaiverText: waiver })).toEqual([]);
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

  it('test_airportTransfers_onlyVpoIncludesOne_luxury_asATransferChoice_noStandardSourceDoes', () => {
    expect(byKey('airport-standard').service.packageInclusions ?? []).toEqual([]);
    // VPO guests pick one transfer: this one or a private vehicle option of the same group.
    expect(byKey('airport-luxury').service.packageInclusions).toEqual([
      { source: 'DIRECT_VPO', quantity: 1, perNight: false, choiceGroup: 'VPO_TRANSFER', choiceOption: 'LUXURY', itemId: null },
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
        { source: 'DIRECT_VPO', quantity: 2, perNight: false, choiceGroup: 'BESPOKE_CHOICE', choiceOption: 'MASSAGE', itemId: null },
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

  it('test_sourceInclusions_breakfastForOtaAgencyAndVpo_yachtGrillGolfForVpo_beachClubForAll', () => {
    expect(byKey('breakfast').service.packageInclusions).toEqual(
      (['OTA', 'MARKETING_AGENCY', 'DIRECT_VPO'] as const).map((source) =>
        expect.objectContaining({ source, quantity: 1, perNight: true })),
    );
    expect(byKey('fire-and-gather').service.packageInclusions).toEqual([
      expect.objectContaining({ source: 'DIRECT_VPO', quantity: 1, perNight: false }),
    ]);
    expect(byKey('yacht').service.packageInclusions).toEqual([expect.objectContaining({ source: 'DIRECT_VPO', quantity: 1 })]);
    expect(byKey('golf').service.packageInclusions).toEqual([
      expect.objectContaining({ source: 'DIRECT_VPO', quantity: 2, choiceGroup: 'BESPOKE_CHOICE', choiceOption: 'GOLF' }),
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

  it('test_planVillas_fillsSlotsByCategory_keepingNames', () => {
    const existing = [villa('Villa 101', "Ka'an"), villa('Villa 102', 'Kuhul')];
    const plan = planVillas(existing, BRANDING_VILLAS);
    expect(plan.updates.map((u) => [u.villa.name, u.spec.category])).toEqual([
      ['Villa 101', 'Ka’an'], ['Villa 102', 'K’uhul'],
    ]);
    expect(plan.creates.map((c) => c.name)).toEqual([
      'Ka’an 2', 'K’uhul 2', 'Náay 1', 'Náay 2', 'Náay 3', 'Náay 4',
    ]);
    expect(plan.conflicts).toEqual([]);
  });

  it('test_planVillas_theResortLayout_fillsAllEightSlots', () => {
    const existing = [
      ...['101', '102'].map((n) => villa(`Villa ${n}`, 'K’uhul')),
      ...['103', '104', '105', '106'].map((n) => villa(`Villa ${n}`, 'Náay')),
      ...['107', '108'].map((n) => villa(`Villa ${n}`, "Ka'an")),
    ];
    const plan = planVillas(existing, BRANDING_VILLAS);
    expect(plan.updates).toHaveLength(8);
    expect(plan.updates.find((u) => u.villa.name === 'Villa 101')?.spec).toMatchObject({ bedrooms: 3, maxAdults: 6 });
    expect([plan.creates, plan.conflicts, plan.missing]).toEqual([[], [], []]);
  });

  it('test_planVillas_extraVillaInOneCategory_isAConflict_andNothingIsCreated', () => {
    const existing = [
      ...['101', '107', '108'].map((n) => villa(`Villa ${n}`, "Ka'an")),
      ...['102', '105'].map((n) => villa(`Villa ${n}`, 'Kuhul')),
      ...['103', '104', '106'].map((n) => villa(`Villa ${n}`, 'Náay')),
    ];
    const plan = planVillas(existing, BRANDING_VILLAS);
    expect(plan.updates).toHaveLength(7);
    expect(plan.creates).toEqual([]);
    expect(plan.conflicts.map((c) => c.name)).toEqual(['Villa 108']);
    expect(plan.missing.map((m) => m.category)).toEqual(['Náay']);
  });

  it('test_planVillaWifi_setsOfficialWifi_byVillaName_only', () => {
    const existing = [
      villa('Villa 104', "Ka'an", { wifi: { ssid: 'Villa 104', password: '12345678' } }),
      villa(' villa  105 ', 'Kuhul', { wifi: { ssid: 'x', password: 'y' } }),
      villa('Villa 106', 'Náay', { wifi: { ssid: 'Villa_106', password: 'Kachavalux106' } }),
      villa('Villa Selva', 'Jungle', { wifi: { ssid: 'Kachava-selva', password: 'lux-selva-2026' } }),
    ];
    expect(planVillaWifi(existing, BRANDING_VILLA_WIFI).map((u) => [u.villa.villaId, u.wifi])).toEqual([
      ['Villa 104', { ssid: 'Villa_104', password: 'Kachavalux104' }],
      [' villa  105 ', { ssid: 'Villa_105', password: 'Kachavalux105' }],
    ]);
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

  it('test_parseArgs_photosWithoutAFolder_isRejected_neverSwallowsTheNextFlag', () => {
    expect(() => parseProvisionArgs(['--project', 'demo', '--photos'])).toThrow(/Invalid argument --photos/);
    expect(() => parseProvisionArgs(['--project', 'demo', '--photos', '--apply'])).toThrow(/Invalid argument --photos/);
    expect(() => parseProvisionArgs(['--project', '--apply'])).toThrow(/Invalid argument --project/);
  });
});

describe('Branding data: in-villa menus (2026-12-13)', () => {
  it('test_luxBar_has the 25 official bottles at the Markup 200% USD prices', () => {
    expect(LUX_BAR_ITEMS).toHaveLength(25);
    expect(LUX_BAR_ITEMS.reduce((sum, i) => sum + (i.priceUSD ?? 0), 0)).toBeCloseTo(5327.87, 2);
    expect(LUX_BAR_ITEMS.find((i) => i.name.en === 'Chivas Regal XV')?.priceUSD).toBe(150.11);
    expect(new Set(LUX_BAR_ITEMS.map((i) => i.sku)).size).toBe(25);
  });

  it('test_luxBar_includes6FreeMixersPerBottle_ofTheGuestsChoice', () => {
    const luxBar = BRANDING_SERVICES.find((s) => s.key === 'lux-bar')!;

    expect(luxBar.service.bar?.mixersPerBottle).toBe(6);
    expect(LUX_BAR_MIXERS.map((i) => [i.name.en, i.priceUSD])).toEqual([
      ['Tonic water', 0], ['Mineral water', 0], ['Coca-Cola', 0], ['Coca-Cola Zero', 0],
    ]);
    expect(luxBar.items).toEqual([...LUX_BAR_ITEMS, ...LUX_BAR_MIXERS]);
  });

  it.each([...PILLOW_ITEMS, ...AROMA_ITEMS, ...LUX_BAR_ITEMS, ...LUX_BAR_MIXERS].map((i) => [i.sku, i] as const))(
    'test_%s_isBilingual_andPassesTheAdminDto', (_sku, item) => {
      expect(item.name.es.trim() && item.description?.es?.trim()).toBeTruthy();
      if (item.category) expect(item.category).toMatch(/^[^|]+ \| [^|]+$/);
      expect(errorsOf(CreateItemDto, item)).toEqual([]);
    },
  );

  it('test_aromas_areTheOfficialScents_withPhotos_andTheirBottleForHousekeeping', () => {
    expect(AROMA_ITEMS.find((i) => i.sku === 'AROMA-MOON-RITUAL')?.description).toEqual({
      en: 'Warm amber and pink pepper layered over rose, jasmine, cardamom, vanilla, and incense—an enveloping, sensual evening ritual.',
      es: 'Ámbar cálido y pimienta rosa sobre notas de rosa, jazmín, cardamomo, vainilla e incienso; un ritual nocturno envolvente y sensual.',
    });
    expect(AROMA_ITEMS.find((i) => i.sku === 'AROMA-SACRED-NIGHT')?.description?.en).toMatch(/^Artisanal mezcal and rich oud/);
    const notes = byKey('sleep-aromatherapy').service.operation?.internalInstructions ?? '';
    for (const bottle of ['Moon Ritual = Red Bird', 'Silent Jungle = Mist Forest', 'Soft Dreams = Noctua', 'Still Waters = Waterfalls', 'Sacred Night = Titán']) {
      expect(notes).toContain(bottle);
    }
    expect(Object.keys(ITEM_PHOTOS['sleep-aromatherapy'] ?? {}).sort()).toEqual(AROMA_ITEMS.map((i) => i.sku).sort());
    expect(ITEM_PHOTOS['sleep-aromatherapy']['AROMA-SOFT-DREAMS'].file).toBe('services/aromatherapy/warm-spa-botanicals-by-the-bedside.jpg');
  });

  it('test_pillowAndAromaMenus_areTheOfficialNames', () => {
    expect(PILLOW_ITEMS.map((i) => i.name.en)).toEqual(['Soft Embrace', 'Kachava Contour Memory Foam Pillow']);
    expect(AROMA_ITEMS.map((i) => i.name.en)).toEqual(['Moon Ritual', 'Silent Jungle', 'Soft Dreams', 'Still Waters', 'Sacred Night']);
  });
});

describe('Branding data: Villa Pre-Stocking chef price list (Costeo 14 dic: 93 Pre-Stock + 12 Minibar)', () => {
  const count = (category: string) => PRESTOCKING_ITEMS.filter((i) => i.category === category).length;

  const priced = PRESTOCKING_ITEMS.filter((i) => i.sku.startsWith('PSC-'));

  it('test_105ChefProducts_plusThe14PersonalCareItems_in11Categories', () => {
    expect(priced).toHaveLength(105);
    expect(PRESTOCKING_ITEMS).toHaveLength(119);
    expect(PRESTOCKING_CATEGORIES.map(count)).toEqual([12, 13, 11, 11, 12, 12, 13, 5, 4, 12, 14]);
    expect(PRESTOCKING_CATEGORIES[9]).toBe('Minibar | Minibar');
  });

  it('test_personalCare_keepsItsSkusAndBrands_unpriced_forTheHostToQuote', () => {
    const care = PRESTOCKING_ITEMS.filter((i) => i.category === 'Personal Care & Travel Essentials | Cuidado personal y esenciales de viaje');
    expect(care.map((i) => i.sku)).toEqual(Array.from({ length: 14 }, (_, n) => `PS-${113 + n}`));
    expect(care[0]).toMatchObject({ name: { en: 'Sunscreen', es: 'Protector solar' }, description: { en: 'Neutrogena SPF 50' }, priceUSD: null, order: 106 });
    expect(care.every((i) => errorsOf(CreateItemDto, i).length === 0)).toBe(true);
  });

  it('test_brandAndPresentation_inTheDescription_andTheSalePriceInUsd', () => {
    // Sale price 133.5 MXN / 19.94 = 6.70 USD; cost 44.5 MXN stays admin-only.
    expect(PRESTOCKING_ITEMS[0]).toMatchObject({
      sku: 'PSC-001', name: { en: 'Chocolate chip cookies', es: 'Galletas con chispas de chocolate' },
      description: { en: 'Chips Ahoy! Original · Pack 267 g', es: 'Chips Ahoy! Original · Paquete 267 g' },
      priceUSD: 6.7, netCostMXN: 44.5,
    });
    expect(PRESTOCKING_ITEMS[104]).toMatchObject({
      sku: 'PSC-105', name: { en: 'Red Bull', es: 'Red Bull' }, category: 'Minibar | Minibar',
      description: { en: 'Red Bull · Can 250 ml', es: 'Red Bull · Lata 250 ml' }, priceUSD: 6.62, netCostMXN: 44,
    });
    expect(PRESTOCKING_USD_RATE_MXN).toBe(19.94);
  });

  it('test_everyChefItemPriced_bilingual_andPassesTheAdminDto', () => {
    for (const item of priced) {
      expect(item.priceUSD).toBeGreaterThan(0);
      expect(Number((item.priceUSD as number).toFixed(2))).toBe(item.priceUSD);
      expect(item.name.es.trim() && item.description?.en?.includes(' · ') && item.description?.es?.includes(' · ')).toBeTruthy();
      expect(item.category).toMatch(/^[^|]+ \| [^|]+$/);
      expect(errorsOf(CreateItemDto, item)).toEqual([]);
    }
  });

  it('test_theServiceIsPricedByItem_inUsd_withSubstitutionAndSpecialRequests', () => {
    const entry = BRANDING_SERVICES.find((s) => s.key === 'villa-prestocking')!;
    expect(entry.service.pricing).toMatchObject({ mode: 'FIXED', amount: null, chargeToFolio: false });
    expect(entry.service.pricing?.note?.en).toContain('1 USD = 19.94 MXN');
    expect(entry.service.pricing?.note?.es).toContain('enlace de pago seguro');
    expect(entry.service.questions?.map((q) => q.id)).toEqual(['substitution', 'special_requests']);
    expect(errorsOf(CreateServiceDto, { ...entry.service, status: 'DISABLED' })).toEqual([]);
  });
});

describe('Branding data: Pillow Menu bedroom', () => {
  it('test_asksTheBedroom_masterAndTwoGuestBedrooms_byVillaSize', () => {
    const entry = BRANDING_SERVICES.find((s) => s.key === 'pillow-menu')!;
    const [bedroom] = entry.service.questions ?? [];
    expect(bedroom).toMatchObject({ id: 'bedroom', type: 'CHOICE', required: true, perGuest: false });
    expect(bedroom.options.map((o) => [o.id, o.label.en, o.label.es, o.minVillaBedrooms ?? null])).toEqual([
      ['room_1', 'Master Bedroom (Room 1)', 'Recámara principal (Habitación 1)', null],
      ['room_2', 'Guest Bedroom (Room 2)', 'Recámara de huéspedes (Habitación 2)', 2],
      ['room_3', 'Guest Bedroom 2 (Room 3)', 'Recámara de huéspedes 2 (Habitación 3)', 3],
    ]);
    expect(errorsOf(CreateServiceDto, { ...entry.service, status: 'DISABLED' })).toEqual([]);
  });
});
