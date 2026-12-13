import request from 'supertest';
import { ITEM_PHOTOS, SERVICE_PHOTOS, VILLA_PHOTO } from '../../src/provisioning/branding/photos.data';
import { BRANDING_SERVICES } from '../../src/provisioning/branding/services.data';
import { brandingPhotoPath, PhotoLibrary } from '../../src/provisioning/branding-photo-library';
import { BrandingProvisioner } from '../../src/provisioning/branding-provisioner';
import { createTestApp, TestApp } from '../support/test-app';

const ADMIN = '/api/v1/admin';
const COVER = { storagePath: 'catalog/services/yacht.jpg', alt: { en: 'Yacht', es: 'Yate' }, usageRightsConfirmed: true };

describe('Master Branding Provisioner', () => {
  let t: TestApp;
  let provisioner: BrandingProvisioner;

  const get = async (path: string) => (await request(t.server()).get(`${ADMIN}${path}`).set(await t.adminHeaders())).body.data;
  const post = async (path: string, body: object) =>
    request(t.server()).post(`${ADMIN}${path}`).set(await t.adminHeaders()).send(body);
  const villa = (name: string, category: string) => post('/villas', {
    name, category, capacity: 8, operationalStatus: 'AVAILABLE', housekeepingStatus: 'CLEAN', maintenanceStatus: 'OK',
  });
  const allServices = async () => (await get('/services?pageSize=100')) as Array<Record<string, any>>;

  beforeEach(async () => {
    t = await createTestApp();
    provisioner = BrandingProvisioner.fromApp(t.app);
  });

  afterEach(() => t.close());

  it('test_dryRun_reportsThePlan_andWritesNothing', async () => {
    const report = await provisioner.run({ apply: false });

    expect(report.mode).toBe('dry-run');
    expect(report.villas.created).toHaveLength(8);
    expect(report.services.created).toHaveLength(BRANDING_SERVICES.length);
    expect(report.settings.changed).toEqual(expect.arrayContaining(['checkInTime', 'stayPolicies', 'portalContent']));
    expect(await get('/villas')).toEqual([]);
    expect(await allServices()).toEqual([]);
    expect((await get('/settings')).checkInTime).toBeNull();
  });

  it('test_apply_provisionsVillasSettingsAndCatalog', async () => {
    const report = await provisioner.run({ apply: true });

    expect(report.mode).toBe('apply');
    const villas = await get('/villas?pageSize=50');
    expect(villas).toHaveLength(8);
    const count = (category: string) => villas.filter((v: any) => v.category === category).length;
    expect([count('Villa K’uhul — Divine'), count('Villa Náay — Dream'), count('Villa Ka’an — Heaven')]).toEqual([2, 4, 2]);
    expect(villas.find((v: any) => v.name === 'Villa 101')).toMatchObject({ category: 'Villa K’uhul — Divine', bedrooms: 3, maxAdults: 6 });
    const settings = await get('/settings');
    expect(settings).toMatchObject({ checkInTime: '15:00', timeZone: 'America/Cancun', requireReleaseWaiver: true });
    expect(settings.stayPolicies.serviceFeePercent).toBe(5);
    expect(settings.airports.map((a: any) => a.code)).toEqual(['CUN', 'TQO']);

    const services = await allServices();
    expect(services).toHaveLength(BRANDING_SERVICES.length);
    expect(services.every((s) => s.status === 'DISABLED')).toBe(true);
    expect(report.services.disabledUntilCover).toHaveLength(BRANDING_SERVICES.length);
    const ids = new Set(services.map((s) => s.id));
    expect(settings.portalContent.featuredSlides.every((s: any) => ids.has(s.targetServiceId))).toBe(true);

    const relaxing = services.find((s) => s.name.en === 'Relaxing')!;
    const items = await get(`/services/${relaxing.id}/items`);
    const sixty = items.find((i: any) => i.name.en === '60 min');
    expect(relaxing.packageInclusions).toEqual([expect.objectContaining({ choiceOption: 'MASSAGE', itemId: sixty.id })]);
  });

  it('test_secondApply_changesNothing', async () => {
    await provisioner.run({ apply: true });
    const again = await provisioner.run({ apply: true });

    expect(again.villas).toMatchObject({ created: [], updated: [], unchanged: 8 });
    expect(again.services).toMatchObject({ created: [], updated: [], unchanged: BRANDING_SERVICES.length });
    expect(again.items).toMatchObject({ created: 0, updated: 0 });
    expect(again.settings.changed).toEqual([]);
  });

  it('test_apply_setsTheWifiFromTheLocalFile_onlyWhenGiven', async () => {
    await villa('Villa 104', "Ka'an");
    const wifi = { 'Villa 104': { ssid: 'Villa_104', password: 'from-local-file' } };

    expect((await provisioner.run({ apply: false })).villas.wifi).toEqual([]);
    const dry = await provisioner.run({ apply: false, wifi });
    expect(dry.villas.wifi).toEqual(['Villa 104']);
    await provisioner.run({ apply: true, wifi });

    const stored = (await get('/villas?pageSize=50')).find((v: any) => v.name === 'Villa 104');
    expect(stored.wifi).toEqual({ ssid: 'Villa_104', password: 'from-local-file' });
    expect((await provisioner.run({ apply: true, wifi })).villas.wifi).toEqual([]);
  });

  it('test_existingRecords_keepNamesCoversAndStatus', async () => {
    await villa('Villa 101', "Ka'an");
    await request(t.server()).patch(`${ADMIN}/settings`).set(await t.adminHeaders())
      .send({ airports: [{ code: 'CUN', name: 'Cancún', departureBufferHours: 3 }] });
    const created = await post('/services', {
      kind: 'EXPERIENCE', section: 'EXPERIENCES', usageType: 'BOOKING', status: 'ACTIVE',
      name: { en: 'Kachava Caribe — Private Yacht Experience', es: 'Yate' }, shortDescription: { en: 'Sail', es: 'Navega' },
      pricing: { mode: 'ON_REQUEST' }, cover: COVER,
    });
    expect(created.status).toBe(201);

    const report = await provisioner.run({ apply: true });

    const villas = await get('/villas?pageSize=50');
    expect(villas.find((v: any) => v.name === 'Villa 101')).toMatchObject({ bedrooms: 3, maxAdults: 6 });
    expect(report.villas.updated).toEqual(['Villa 101']);
    const yacht = (await allServices()).find((s) => s.id === created.body.data.id)!;
    expect(yacht).toMatchObject({ status: 'ACTIVE', name: { en: 'Kachava Caribe Private Yacht' } });
    expect(yacht.cover.storagePath).toBe(COVER.storagePath);
    const settings = await get('/settings');
    expect(settings.airports.map((a: any) => [a.code, a.name])).toEqual([['CUN', 'Cancún'], ['TQO', 'Tulum International Airport']]);
    const yachtSlide = settings.portalContent.featuredSlides.find((s: any) => s.id === 'yacht');
    expect(yachtSlide).toMatchObject({ targetServiceId: yacht.id, imageUrlOrPath: COVER.storagePath });
  });

  it('test_itemsWithoutSku_matchByName_andServicesOutsideTheBranding_areListedUntouched', async () => {
    const massage = await post('/services', {
      kind: 'WELLNESS', section: 'WELLNESS', usageType: 'BOOKING',
      name: { en: 'Relaxing', es: 'Relajante' }, shortDescription: { en: 'Unwind', es: 'Relájate' },
      pricing: { mode: 'FIXED' },
    });
    const id = massage.body.data.id;
    await post(`/services/${id}/items`, { name: { en: '60 min', es: '60 min' }, priceUSD: 145, order: 1 });
    await post('/services', {
      kind: 'WELLNESS', section: 'WELLNESS', usageType: 'BOOKING',
      name: { en: 'In-villa massage', es: 'Masaje en villa' }, pricing: { mode: 'ON_REQUEST' },
    });

    const report = await provisioner.run({ apply: true });

    const items = await get(`/services/${id}/items`);
    expect(items.map((i: any) => [i.name.en, i.sku]).sort()).toEqual([
      ['60 min', 'MASSAGE-RELAXING-60'], ['90 min', 'MASSAGE-RELAXING-90'],
    ]);
    expect(report.services.untouched).toEqual(['In-villa massage']);
    const relaxing = (await allServices()).find((s) => s.id === id)!;
    const sixty = items.find((i: any) => i.name.en === '60 min');
    expect(relaxing.packageInclusions).toEqual([expect.objectContaining({ itemId: sixty.id })]);
    expect((await provisioner.run({ apply: true })).services.updated).toEqual([]);
  });

  it('test_theOldLayout_movesToTheOfficialCategories_byVillaNumber', async () => {
    await villa('Villa 101', 'Ka’an VIP');
    for (const n of ['104', '107']) await villa(`Villa ${n}`, "Ka'an");
    for (const n of ['102', '105', '108']) await villa(`Villa ${n}`, 'Kuhul');
    for (const n of ['103', '106']) await villa(`Villa ${n}`, 'Náay');

    const dry = await provisioner.run({ apply: false });
    expect(dry.villas.updated).toHaveLength(8);
    expect((await get('/villas?pageSize=50')).find((v: any) => v.name === 'Villa 107').category).toBe("Ka'an");

    await provisioner.run({ apply: true });
    const villas = await get('/villas?pageSize=50');
    const byName = Object.fromEntries(villas.map((v: any) => [v.name, v.category]));
    expect(byName).toEqual({
      'Villa 101': 'Villa K’uhul — Divine', 'Villa 102': 'Villa K’uhul — Divine',
      'Villa 103': 'Villa Náay — Dream', 'Villa 104': 'Villa Náay — Dream',
      'Villa 105': 'Villa Náay — Dream', 'Villa 106': 'Villa Náay — Dream',
      'Villa 107': 'Villa Ka’an — Heaven', 'Villa 108': 'Villa Ka’an — Heaven',
    });
  });

  it('test_anUnknownVilla_isReported_andNoNinthVillaIsCreated', async () => {
    await villa('Villa 101', 'Kuhul');
    await villa('Villa Selva', 'Jungle');

    const report = await provisioner.run({ apply: true });

    expect(report.villas.conflicts).toEqual(['Villa Selva (Jungle)']);
    expect(report.villas.missing).toEqual(['Villa 102', 'Villa 103', 'Villa 104', 'Villa 105', 'Villa 106', 'Villa 107', 'Villa 108']);
    expect(report.villas.created).toEqual([]);
    expect(await get('/villas?pageSize=50')).toHaveLength(2);
  });

  describe('photos', () => {
    /** Records uploads; files listed in [missing] are reported as not found. */
    const fakeLibrary = (missing: string[] = []): PhotoLibrary & { uploads: string[] } => ({
      uploads: [],
      problem: (file) => (missing.includes(file) ? `${file} not found` : null),
      async upload(_file, storagePath) { this.uploads.push(storagePath); },
    });
    const yachtPhotos = SERVICE_PHOTOS.yacht;

    it('test_dryRun_reportsThePhotoPlan_andUploadsNothing', async () => {
      const library = fakeLibrary();
      const report = await provisioner.run({ apply: false, photos: library });

      expect(library.uploads).toEqual([]);
      expect(report.photos?.assigned).toEqual(expect.arrayContaining(['Kachava Caribe Private Yacht']));
      expect(report.photos?.uploaded).toBeGreaterThan(0);
    });

    it('test_apply_setsCoversGalleriesVillaHeroes_andTheSlideCovers', async () => {
      const library = fakeLibrary();
      const report = await provisioner.run({ apply: true, photos: library });

      const yacht = (await allServices()).find((s) => s.name.en === 'Kachava Caribe Private Yacht')!;
      expect(yacht.cover).toMatchObject({
        storagePath: brandingPhotoPath('services/yacht', yachtPhotos.cover.file), alt: yachtPhotos.cover.alt,
      });
      expect(yacht.gallery).toHaveLength(yachtPhotos.gallery.length);
      const villas = await get('/villas?pageSize=50');
      const facade = brandingPhotoPath('villas', VILLA_PHOTO.file);
      expect(villas.map((v: any) => v.heroImage?.storagePath)).toEqual(Array(8).fill(facade));
      expect(library.uploads.filter((p) => p === facade)).toHaveLength(1);
      const slide = (await get('/settings')).portalContent.featuredSlides.find((s: any) => s.id === 'yacht');
      expect(slide.imageUrlOrPath).toBe(yacht.cover.storagePath);
      expect(library.uploads).toContain(yacht.cover.storagePath);
      expect(report.services.disabledUntilCover).not.toContain('Kachava Caribe Private Yacht');
    });

    it('test_secondApply_uploadsNothing_andChangesNothing', async () => {
      await provisioner.run({ apply: true, photos: fakeLibrary() });
      const library = fakeLibrary();
      const again = await provisioner.run({ apply: true, photos: library });

      expect(library.uploads).toEqual([]);
      expect(again.photos).toMatchObject({ uploaded: 0, assigned: [] });
      expect(again.services.updated).toEqual([]);
      expect(again.settings.changed).toEqual([]);
    });

    it('test_apply_welcomeModal_showsEveryServiceWithItsCover', async () => {
      const report = await provisioner.run({ apply: true, photos: fakeLibrary() });

      const modal = (await get('/settings')).portalContent.welcomeModal;
      const services = await allServices();
      expect(modal.enabled).toBe(true);
      expect(modal.slides).toHaveLength(6);
      for (const slide of modal.slides) {
        const target = services.find((s) => s.id === slide.targetServiceId)!;
        expect(slide.imageUrlOrPath).toBe(target.cover.storagePath);
      }
      expect(report.welcomeModal.hidden).toEqual([]);
    });

    it('test_apply_photographsTheBreakfastDishes_butKeepsAStaffDishPhoto', async () => {
      await provisioner.run({ apply: true });
      const breakfast = (await allServices()).find((s) => s.name.en === 'Gourmet Chef In-Villa Breakfast')!;
      const dishes = async () => (await get(`/services/${breakfast.id}/items?pageSize=50`)) as Array<Record<string, any>>;
      const waffle = (await dishes()).find((d) => d.sku === 'BREAKFAST-CACAO-WAFFLE')!;
      await request(t.server()).patch(`${ADMIN}/services/${breakfast.id}/items/${waffle.id}`)
        .set(await t.adminHeaders()).send({ image: { ...COVER, storagePath: 'catalog/services/items/staff.jpg' } }).expect(200);

      const report = await provisioner.run({ apply: true, photos: fakeLibrary() });

      const bySku = new Map((await dishes()).map((d) => [d.sku, d]));
      const tropical = ITEM_PHOTOS.breakfast['BREAKFAST-TROPICAL-GARDEN'];
      expect(bySku.get('BREAKFAST-TROPICAL-GARDEN')!.image).toMatchObject({
        storagePath: brandingPhotoPath('services/breakfast/items', tropical.file), alt: tropical.alt,
      });
      expect(bySku.get('BREAKFAST-CACAO-WAFFLE')!.image.storagePath).toBe('catalog/services/items/staff.jpg');
      expect(report.photos?.kept).toContain('Gourmet Chef In-Villa Breakfast · Cacao Waffle');
      const again = await provisioner.run({ apply: true, photos: fakeLibrary() });
      expect(again.photos?.uploaded).toBe(0);
    });

    it('test_staffPhotos_areKept', async () => {
      const created = await post('/services', {
        kind: 'EXPERIENCE', section: 'EXPERIENCES', usageType: 'BOOKING', status: 'ACTIVE',
        name: { en: 'Kachava Caribe Private Yacht', es: 'Yate' }, shortDescription: { en: 'Sail', es: 'Navega' },
        pricing: { mode: 'ON_REQUEST' }, cover: COVER,
      });

      const report = await provisioner.run({ apply: true, photos: fakeLibrary() });

      const yacht = (await allServices()).find((s) => s.id === created.body.data.id)!;
      expect(yacht.cover.storagePath).toBe(COVER.storagePath);
      expect(yacht.gallery).toEqual([]);
      expect(report.photos?.kept).toEqual(['Kachava Caribe Private Yacht']);
    });

    it('test_servicesThatGetTheirFirstCover_areActivated_exceptForcedDisabled', async () => {
      const report = await provisioner.run({ apply: true, photos: fakeLibrary() });

      const services = await allServices();
      const status = (en: string) => services.find((s) => s.name.en === en)!.status;
      expect(status('Housekeeping & Turndown Schedule')).toBe('ACTIVE');
      expect(status('Boutique Gym')).toBe('ACTIVE');
      expect(status('Whale Shark Encounter')).toBe('DISABLED');
      expect(status('Babysitter')).toBe('DISABLED');
      expect(report.photos?.activated).toEqual(expect.arrayContaining(['Housekeeping & Turndown Schedule', 'Boutique Gym']));
      expect(report.photos?.activated).not.toContain('Whale Shark Encounter');

      const again = await provisioner.run({ apply: true, photos: fakeLibrary() });
      expect(again.photos?.activated).toEqual([]);
    });

    it('test_serviceDisabledByStaff_afterItGotItsCover_staysDisabled', async () => {
      await provisioner.run({ apply: true, photos: fakeLibrary() });
      const laundry = (await allServices()).find((s) => s.name.en === 'Laundry Service')!;
      await request(t.server()).patch(`${ADMIN}/services/${laundry.id}`).set(await t.adminHeaders()).send({ status: 'DISABLED' });

      const report = await provisioner.run({ apply: true, photos: fakeLibrary() });

      expect((await allServices()).find((s) => s.id === laundry.id)!.status).toBe('DISABLED');
      expect(report.photos?.activated).toEqual([]);
    });

    it('test_demoPlaceholderCovers_areReplacedByTheBank', async () => {
      const created = await post('/services', {
        kind: 'EXPERIENCE', section: 'EXPERIENCES', usageType: 'BOOKING', status: 'ACTIVE',
        name: { en: 'Kachava Caribe Private Yacht', es: 'Yate' }, shortDescription: { en: 'Sail', es: 'Navega' },
        pricing: { mode: 'ON_REQUEST' }, cover: { ...COVER, storagePath: 'catalog/services/demo-yacht.jpg' },
      });

      const report = await provisioner.run({ apply: true, photos: fakeLibrary() });

      const yacht = (await allServices()).find((s) => s.id === created.body.data.id)!;
      expect(yacht.cover.storagePath).toBe(brandingPhotoPath('services/yacht', yachtPhotos.cover.file));
      expect(yacht.status).toBe('ACTIVE');
      expect(report.photos?.kept).toEqual([]);
    });

    it('test_missingGalleryPhoto_isReported_andTheRestIsStillAssigned', async () => {
      const missing = yachtPhotos.gallery[0].file;
      const report = await provisioner.run({ apply: true, photos: fakeLibrary([missing]) });

      const yacht = (await allServices()).find((s) => s.name.en === 'Kachava Caribe Private Yacht')!;
      expect(yacht.cover.storagePath).toBe(brandingPhotoPath('services/yacht', yachtPhotos.cover.file));
      expect(yacht.gallery).toHaveLength(yachtPhotos.gallery.length - 1);
      expect(report.photos?.problems).toEqual([`${missing} not found`]);
    });

    it('test_bankCover_withAStaffGalleryPhoto_isKept', async () => {
      await provisioner.run({ apply: true, photos: fakeLibrary() });
      const yacht = (await allServices()).find((s) => s.name.en === 'Kachava Caribe Private Yacht')!;
      await request(t.server()).patch(`${ADMIN}/services/${yacht.id}`).set(await t.adminHeaders())
        .send({ gallery: [...yacht.gallery.map((g: any) => ({ storagePath: g.storagePath, alt: g.alt })), COVER] }).expect(200);

      const report = await provisioner.run({ apply: true, photos: fakeLibrary() });

      expect(report.photos?.kept).toContain('Kachava Caribe Private Yacht');
      const after = (await allServices()).find((s) => s.id === yacht.id)!;
      expect(after.gallery.map((g: any) => g.storagePath)).toContain(COVER.storagePath);
    });

    it('test_villaWithAStaffHero_isKept', async () => {
      const created = await villa('Villa 101', 'Villa K’uhul — Divine');
      await request(t.server()).patch(`${ADMIN}/villas/${created.body.data.id}`).set(await t.adminHeaders())
        .send({ heroImage: { storagePath: 'catalog/villas/own.jpg', alt: { en: 'Own', es: 'Propia' } } }).expect(200);

      const report = await provisioner.run({ apply: true, photos: fakeLibrary() });

      expect(report.photos?.kept).toContain('Villa 101');
      const villas = await get('/villas?pageSize=50');
      expect(villas.find((v: any) => v.id === created.body.data.id).heroImage.storagePath).toBe('catalog/villas/own.jpg');
    });

    it('test_uploadFailure_stopsTheRun_beforeAssigningThatService_andARerunRecovers', async () => {
      const failing: PhotoLibrary = { problem: () => null, upload: async () => { throw new Error('HTTP 503'); } };

      await expect(provisioner.run({ apply: true, photos: failing })).rejects.toThrow(/503/);
      expect((await allServices()).every((s) => !s.cover)).toBe(true);

      const report = await provisioner.run({ apply: true, photos: fakeLibrary() });
      expect(report.photos?.problems).toEqual([]);
      expect((await allServices()).find((s) => s.name.en === 'Kachava Caribe Private Yacht')!.cover).not.toBeNull();
    });

    it('test_missingFiles_areReported_andLeftOut', async () => {
      const missing = yachtPhotos.cover.file;
      const report = await provisioner.run({ apply: true, photos: fakeLibrary([missing]) });

      expect(report.photos?.problems).toEqual([`${missing} not found`]);
      const yacht = (await allServices()).find((s) => s.name.en === 'Kachava Caribe Private Yacht')!;
      expect(yacht.cover).toBeNull();
    });
  });

  it('test_withoutPhotos_everyWelcomeSlideIsHidden_andReported', async () => {
    const report = await provisioner.run({ apply: true });

    const modal = (await get('/settings')).portalContent.welcomeModal;
    expect(modal).toMatchObject({ enabled: true, slides: [] });
    expect(report.welcomeModal).toEqual({
      shown: [], hidden: ['airport-luxury', 'yacht', 'golf', 'massage-relaxing', 'breakfast', 'fire-and-gather'],
    });
  });

  it('test_prestockingRows_upsertIntoTheStockingService', async () => {
    const rows = [
      { sku: 'PS-WATER', name: { en: 'Water', es: 'Agua' }, category: 'Drinks', priceUSD: 4, order: 1 },
      { sku: 'PS-COFFEE', name: { en: 'Coffee', es: 'Café' }, category: 'Pantry', priceUSD: 12, order: 2 },
    ];
    const report = await provisioner.run({ apply: true, prestocking: rows });

    const stocking = (await allServices()).find((s) => s.kind === 'VILLA_STOCKING')!;
    const items = await get(`/services/${stocking.id}/items`);
    expect(items.map((i: any) => i.sku).sort()).toEqual(['PS-COFFEE', 'PS-WATER']);
    expect(report.items.created).toBeGreaterThanOrEqual(2);
  });
});
