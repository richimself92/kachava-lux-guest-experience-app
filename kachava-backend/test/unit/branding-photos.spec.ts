import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import { CatalogImageStoragePort } from '../../src/domain/ports/repository.ports';
import { BRANDING_PHOTO_PREFIX, brandingPhotoPath, LocalPhotoLibrary } from '../../src/provisioning/branding-photo-library';
import { ITEM_PHOTOS, SERVICE_PHOTOS, VILLA_PHOTO, PhotoSpec } from '../../src/provisioning/branding/photos.data';
import { BRANDING_SERVICES } from '../../src/provisioning/branding/services.data';
import { GALLERY_MAX_IMAGES } from '../../src/domain/catalog/catalog.models';

const allPhotos = (): PhotoSpec[] => [
  ...Object.values(SERVICE_PHOTOS).flatMap((set) => [set.cover, ...set.gallery]),
  ...Object.values(ITEM_PHOTOS).flatMap((bySku) => Object.values(bySku)),
  VILLA_PHOTO,
];

describe('Branding photos: menu items', () => {
  it('test_everyItemPhoto_targetsAProvisionedItemOfItsService', () => {
    for (const [key, bySku] of Object.entries(ITEM_PHOTOS)) {
      const skus = new Set(BRANDING_SERVICES.find((s) => s.key === key)?.items.map((i) => i.sku));
      expect(Object.keys(bySku).filter((sku) => !skus.has(sku))).toEqual([]);
    }
  });

  it('test_breakfastDishes_photographed_fromTheFoodSession_onePhotoPerDish', () => {
    const photos = Object.values(ITEM_PHOTOS.breakfast);
    expect(photos.length).toBeGreaterThanOrEqual(12);
    expect(photos.every((p) => p.file.startsWith('services/food/'))).toBe(true);
    expect(new Set(photos.map((p) => p.file)).size).toBe(photos.length);
  });
});

describe('Branding photos: selection', () => {
  it('test_villaPrestocking_coverIsTheKachavaLuxKitchen', () => {
    expect(SERVICE_PHOTOS['villa-prestocking']?.cover.file).toBe('villas/kaan-vip-101/KG_101_56.jpg');
    expect(SERVICE_PHOTOS['villa-prestocking']?.gallery).toEqual([]);
  });

  it('test_everyPhotoSet_targetsAProvisionedService', () => {
    const keys = new Set(BRANDING_SERVICES.map((s) => s.key));
    expect(Object.keys(SERVICE_PHOTOS).filter((key) => !keys.has(key))).toEqual([]);
  });

  it('test_galleries_fitTheCatalogLimit_andRepeatNoCover', () => {
    for (const set of Object.values(SERVICE_PHOTOS)) {
      expect(set.gallery.length).toBeLessThanOrEqual(GALLERY_MAX_IMAGES);
      expect(set.gallery.map((p) => p.file)).not.toContain(set.cover.file);
    }
  });

  it('test_everyPhoto_isABankJpeg_withBilingualAltText', () => {
    for (const photo of allPhotos()) {
      expect(photo.file).toMatch(/^[A-Za-z0-9_-]+(\/[A-Za-z0-9_-]+)*\/[^/]+\.jpe?g$/);
      expect(photo.alt.en.trim() && photo.alt.es.trim()).toBeTruthy();
    }
  });

  it('test_everyVilla_showsTheVillaFacade_withAGenericAlt', () => {
    expect(VILLA_PHOTO.file).toBe('villas/kaan-vip-101/KG_101_70.jpg');
    expect(`${VILLA_PHOTO.alt.en} ${VILLA_PHOTO.alt.es}`).not.toMatch(/VIP/i);
  });

  it('test_newPhotoSets_gymBeachClubAndRuins', () => {
    expect(SERVICE_PHOTOS['boutique-gym'].cover.file).toMatch(/^amenities\/gym\//);
    expect(SERVICE_PHOTOS['gym-opening'].cover.file).toMatch(/^amenities\/gym\//);
    expect(SERVICE_PHOTOS['beach-club'].cover.file).toMatch(/^services\/yacht\/KG_BOAT/);
    expect(SERVICE_PHOTOS['maya-ruins'].cover.file).toMatch(/^services\/maya-ruins\//);
    expect(SERVICE_PHOTOS.golf.cover.file).toMatch(/^services\/PGA_RIVIERAMAYA\//);
    expect(SERVICE_PHOTOS['massage-relaxing'].cover.file).toMatch(/^services\/invilla_massage\//);
  });
});

describe('Branding photos: storage paths', () => {
  it('test_brandingPhotoPath_makesBankNamesStorageSafe', () => {
    expect(brandingPhotoPath('services/golf', 'services/PGA_RIVIERAMAYA/PHOTO-2026-10-15 3.jpg'))
      .toBe('catalog/branding/services/golf/PHOTO-2026-10-15-3.jpg');
    expect(brandingPhotoPath('services/golf', 'x/fc_o (1).jpg')).toBe('catalog/branding/services/golf/fc_o-1.jpg');
  });

  it('test_brandingPhotoPath_isADeterministicCatalogPath', () => {
    expect(brandingPhotoPath('services/yacht', 'services/yacht/KG_BOAT4.jpg')).toBe(`${BRANDING_PHOTO_PREFIX}services/yacht/KG_BOAT4.jpg`);
    expect(BRANDING_PHOTO_PREFIX).toBe('catalog/branding/');
  });
});

describe('LocalPhotoLibrary', () => {
  let root: string;
  const signed: Array<{ path: string; contentType: string }> = [];
  const storage: CatalogImageStoragePort = {
    signUpload: async ({ path: p, contentType }) => {
      signed.push({ path: p, contentType });
      return { uploadUrl: `https://upload.test/${p}`, method: 'POST', headers: { 'Content-Type': contentType }, expiresAt: '' };
    },
    publicUrl: (p) => `https://public.test/${p}`,
  };

  beforeEach(() => {
    root = fs.mkdtempSync(path.join(os.tmpdir(), 'photo-bank-'));
    fs.mkdirSync(path.join(root, 'services/yacht'), { recursive: true });
    fs.writeFileSync(path.join(root, 'services/yacht/boat.jpg'), Buffer.from([1, 2, 3]));
    signed.length = 0;
  });

  afterEach(() => fs.rmSync(root, { recursive: true, force: true }));

  it('test_problem_isNullForAValidPhoto_andExplainsMissingTooLargeOrWrongType', () => {
    fs.writeFileSync(path.join(root, 'big.jpg'), Buffer.alloc(5 * 1024 * 1024 + 1));
    fs.writeFileSync(path.join(root, 'notes.txt'), 'x');
    const library = new LocalPhotoLibrary(root, storage);

    expect(library.problem('services/yacht/boat.jpg')).toBeNull();
    expect(library.problem('services/yacht/missing.jpg')).toMatch(/not found/);
    expect(library.problem('big.jpg')).toMatch(/5 MB/);
    expect(library.problem('notes.txt')).toMatch(/JPEG, PNG or WebP/);
  });

  it('test_problem_acceptsUppercaseAndJpegExtensions_andRejectsAFolder', () => {
    fs.writeFileSync(path.join(root, 'UPPER.JPG'), Buffer.from([1]));
    fs.writeFileSync(path.join(root, 'long.jpeg'), Buffer.from([1]));
    fs.mkdirSync(path.join(root, 'folder.jpg'));
    const library = new LocalPhotoLibrary(root, storage);

    expect(library.problem('UPPER.JPG')).toBeNull();
    expect(library.problem('long.jpeg')).toBeNull();
    expect(library.problem('folder.jpg')).toMatch(/not a file/);
  });

  it('test_upload_ofAJpegFile_isSignedAsImageJpeg', async () => {
    fs.writeFileSync(path.join(root, 'long.jpeg'), Buffer.from([1]));
    const fetchFn = (async () => ({ ok: true, status: 200 }) as Response) as unknown as typeof fetch;
    await new LocalPhotoLibrary(root, storage, fetchFn).upload('long.jpeg', 'catalog/branding/long.jpeg');
    expect(signed[0].contentType).toBe('image/jpeg');
  });

  it('test_upload_signsTheStoragePath_andSendsTheBytes', async () => {
    const sent: Array<{ url: string; method?: string; body: Buffer }> = [];
    const fetchFn = (async (url: string, init: RequestInit) => {
      sent.push({ url, method: init.method, body: init.body as Buffer });
      return { ok: true, status: 200 } as Response;
    }) as unknown as typeof fetch;
    const library = new LocalPhotoLibrary(root, storage, fetchFn);

    await library.upload('services/yacht/boat.jpg', 'catalog/branding/services/yacht/boat.jpg');

    expect(signed).toEqual([{ path: 'catalog/branding/services/yacht/boat.jpg', contentType: 'image/jpeg' }]);
    expect(sent).toHaveLength(1);
    expect(sent[0]).toMatchObject({ url: 'https://upload.test/catalog/branding/services/yacht/boat.jpg', method: 'POST' });
    expect([...sent[0].body]).toEqual([1, 2, 3]);
  });

  it('test_upload_failsWhenStorageRejects', async () => {
    const fetchFn = (async () => ({ ok: false, status: 403 }) as Response) as unknown as typeof fetch;
    const library = new LocalPhotoLibrary(root, storage, fetchFn);

    await expect(library.upload('services/yacht/boat.jpg', 'catalog/branding/x.jpg')).rejects.toThrow(/403/);
  });
});
