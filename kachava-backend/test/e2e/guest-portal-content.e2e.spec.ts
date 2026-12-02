import request from 'supertest';
import { createTestApp, ensureResortTimeZone, TestApp } from '../support/test-app';

const ADMIN = '/api/v1/admin';

const text = (en: string, es: string) => ({ en, es });

/** Every block of the guest portal content, as the Command Center sends it. */
const portalContent = () => ({
  welcomeTitle: text('Welcome to Kachava Lux', 'Bienvenido a Kachava Lux'),
  welcomeSubtitle: text('Expedite your Villa Check-In', 'Agiliza el check-in de tu Villa'),
  heroImageUrlOrPath: 'https://img.test/hero.jpg',
  checkInInstructions: text('Your Resort Host welcomes you at 3:00 PM.', 'Tu Resort Host te recibe a las 3:00 PM.'),
  villaInformation: text('Private pool and terrace.', 'Alberca privada y terraza.'),
  houseRules: text('Quiet hours 11 PM–7 AM.', 'Horas de silencio 11 PM–7 AM.'),
  mapDirections: {
    address: text('Gate 1, coastal road', 'Acceso 1, carretera costera'),
    coordinatesLabel: '20.6296° N, 87.0739° W',
    mapUrl: 'https://maps.test/kachava',
  },
  featuredSlides: [
    {
      id: 'slide-1', title: text('Sunset sail', 'Velero al atardecer'), subtitle: text('Sail away', 'Navega'),
      imageUrlOrPath: 'catalog/slides/sail.jpg', targetServiceId: 'svc_sail',
    },
    {
      id: 'slide-2', title: text('Our journal', 'Nuestro diario'), subtitle: text('Read', 'Lee'),
      imageUrlOrPath: 'assets/brand/kachava-composition.png', externalUrl: 'https://journal.test',
    },
  ],
  contactAndSocials: {
    messagingPhone: '+1 555 0100',
    reservationsEmail: 'stay@resort.test',
    instagram: 'https://instagram.test/resort',
    tiktok: '',
    facebook: '',
    youtube: '',
    spotify: 'https://spotify.test/playlist',
    footerFinePrint: text('© Resort', '© Resort'),
  },
});

describe('Guest portal content (settings → guest stay view)', () => {
  let t: TestApp;

  const patch = async (body: object) =>
    request(t.server()).patch(`${ADMIN}/settings`).set(await t.adminHeaders()).send(body);

  async function createStay() {
    await ensureResortTimeZone(t);
    const headers = await t.adminHeaders();
    const v = await request(t.server()).post(`${ADMIN}/villas`).set(headers).send({
      name: 'Ka’an 1', category: 'Private 3-Bedroom Villa', capacity: 8, operationalStatus: 'AVAILABLE',
      housekeepingStatus: 'CLEAN', maintenanceStatus: 'OK',
    });
    const s = await request(t.server()).post(`${ADMIN}/stays`).set(headers).send({
      guestName: 'Ana Portal', villaId: v.body.data.id, checkIn: '2026-12-03', checkOut: '2026-12-07',
      adultsCount: 2, childrenUnder3Count: 1, reservationCode: 'KL-4821',
    });
    return `/api/v1/stays/${s.body.data.stay.guestTokenUuid}`;
  }

  beforeEach(async () => {
    t = await createTestApp();
  });

  afterEach(() => t.close());

  it('test_settings_portalContent_startsEmpty', async () => {
    const res = await request(t.server()).get(`${ADMIN}/settings`).set(await t.adminHeaders());
    expect(res.body.data.portalContent).toEqual({
      welcomeTitle: text('', ''),
      welcomeSubtitle: text('', ''),
      heroImageUrlOrPath: '',
      checkInInstructions: text('', ''),
      villaInformation: text('', ''),
      houseRules: text('', ''),
      mapDirections: { address: text('', ''), coordinatesLabel: '', mapUrl: '' },
      featuredSlides: [],
      contactAndSocials: {
        messagingPhone: '', reservationsEmail: '', instagram: '', tiktok: '', facebook: '', youtube: '',
        spotify: '', footerFinePrint: text('', ''),
      },
    });
  });

  it('test_patchPortalContent_replacesTheBlock_andTrimsText', async () => {
    const body = portalContent();
    body.welcomeTitle = text('  Welcome to Kachava Lux ', 'Bienvenido a Kachava Lux');
    const res = await patch({ portalContent: body });

    expect(res.status).toBe(200);
    expect(res.body.data.portalContent.welcomeTitle.en).toBe('Welcome to Kachava Lux');
    expect(res.body.data.portalContent.featuredSlides).toEqual([
      expect.objectContaining({ id: 'slide-1', targetServiceId: 'svc_sail', externalUrl: null }),
      expect.objectContaining({ id: 'slide-2', targetServiceId: null, externalUrl: 'https://journal.test' }),
    ]);
    const second = await patch({ portalContent: { ...portalContent(), featuredSlides: [] } });
    expect(second.body.data.portalContent.featuredSlides).toEqual([]);
  });

  it.each([
    ['a map link that is not a URL', { mapDirections: { ...portalContent().mapDirections, mapUrl: 'not a url' } }],
    ['an email that is not an email', { contactAndSocials: { ...portalContent().contactAndSocials, reservationsEmail: 'x' } }],
    ['a social link that is not a URL', { contactAndSocials: { ...portalContent().contactAndSocials, instagram: 'insta' } }],
    ['too many slides', { featuredSlides: Array.from({ length: 13 }, (_, i) => ({ ...portalContent().featuredSlides[0], id: `s${i}` })) }],
    ['a slide without image', { featuredSlides: [{ ...portalContent().featuredSlides[0], imageUrlOrPath: '' }] }],
  ])('test_patchPortalContent_rejects_%s', async (_label, override) => {
    const res = await patch({ portalContent: { ...portalContent(), ...override } });
    expect(res.status).toBe(400);
  });

  it('test_patchPortalContent_duplicateSlideIds_is422', async () => {
    const slide = portalContent().featuredSlides[0];
    const res = await patch({ portalContent: { ...portalContent(), featuredSlides: [slide, slide] } });
    expect(res.status).toBe(422);
  });

  it('test_guestStayView_carriesPortalContent_stayTimes_andVillaSummary', async () => {
    await patch({ portalContent: portalContent(), checkInTime: '15:00', checkOutTime: '11:00' });
    const guest = await createStay();

    const res = await request(t.server()).get(guest);

    expect(res.status).toBe(200);
    const data = res.body.data;
    expect(data).toMatchObject({ adultsCount: 2, childrenUnder3Count: 1, reservationCode: 'KL-4821' });
    expect(data.villa.category).toBe('Private 3-Bedroom Villa');
    expect(data.portal.stayTimes).toEqual({ checkInTime: '15:00', checkOutTime: '11:00' });
    expect(data.portal.welcomeTitle).toEqual(text('Welcome to Kachava Lux', 'Bienvenido a Kachava Lux'));
    expect(data.portal.houseRules.en).toBe('Quiet hours 11 PM–7 AM.');
    expect(data.portal.contactAndSocials).toMatchObject({
      reservationsEmail: 'stay@resort.test', instagram: 'https://instagram.test/resort',
    });
  });

  it('test_guestStayView_resolvesSlideAndHeroImages', async () => {
    await patch({ portalContent: portalContent() });
    const guest = await createStay();

    const portal = (await request(t.server()).get(guest)).body.data.portal;

    expect(portal.heroImageUrl).toBe('https://img.test/hero.jpg');
    const [stored, bundled] = portal.featuredSlides;
    expect(stored.imageUrl).toMatch(/catalog\/slides\/sail\.jpg$/);
    expect(stored.imageUrl).not.toBe('catalog/slides/sail.jpg');
    expect(bundled.imageUrl).toBe('assets/brand/kachava-composition.png');
    expect(stored).not.toHaveProperty('imageUrlOrPath');
  });

  it('test_guestStayView_unconfiguredPortal_isEmptyNotInvented', async () => {
    const guest = await createStay();
    const portal = (await request(t.server()).get(guest)).body.data.portal;
    expect(portal.welcomeTitle).toEqual(text('', ''));
    expect(portal.heroImageUrl).toBeNull();
    expect(portal.featuredSlides).toEqual([]);
    expect(portal.stayTimes).toEqual({ checkInTime: null, checkOutTime: null });
  });
});
