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
    urgentPhone: '+52 984 000 0000',
    responseTime: text('Usually within 15 minutes', 'Normalmente en 15 minutos'),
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
        spotify: '', footerFinePrint: text('', ''), urgentPhone: '', responseTime: text('', ''),
      },
      faq: [],
      emergencyContacts: [],
      welcomeModal: {
        enabled: false, eyebrow: text('', ''), headline: text('', ''), story: text('', ''), slides: [],
        packageCopy: { eyebrow: text('', ''), headline: text('', ''), story: text('', '') },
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

  it('test_faqAndEmergencyContacts_saveTrimmed_dropBlankRows_andReachTheGuest', async () => {
    const res = await patch({
      portalContent: {
        ...portalContent(),
        faq: [
          { question: text(' Is the pool heated? ', '¿La alberca es climatizada?'), answer: text('Yes.', 'Sí.') },
          { question: text('', ''), answer: text('', '') },
        ],
        emergencyContacts: [
          { label: text('Red Cross', 'Cruz Roja'), phone: ' 065 ' },
          { label: text('', ''), phone: '' },
        ],
      },
    });

    expect(res.status).toBe(200);
    expect(res.body.data.portalContent.faq).toEqual([
      { question: text('Is the pool heated?', '¿La alberca es climatizada?'), answer: text('Yes.', 'Sí.') },
    ]);
    expect(res.body.data.portalContent.emergencyContacts).toEqual([{ label: text('Red Cross', 'Cruz Roja'), phone: '065' }]);
    const portal = (await request(t.server()).get(await createStay())).body.data.portal;
    expect(portal.faq).toHaveLength(1);
    expect(portal.emergencyContacts).toEqual([{ label: text('Red Cross', 'Cruz Roja'), phone: '065' }]);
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
      urgentPhone: '+52 984 000 0000', responseTime: text('Usually within 15 minutes', 'Normalmente en 15 minutos'),
    });
    // The Resort Host's hours (Settings › office hours) reach the guest.
    expect(data.portal.hostHours).toEqual({ start: '09:00', end: '18:00' });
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

  describe('welcome modal', () => {
    const welcomeModal = () => ({
      enabled: true,
      eyebrow: text(' MORE THAN A STAY ', 'MÁS QUE UNA ESTANCIA'),
      headline: text('Welcome, {firstName}', 'Bienvenida, {firstName}'),
      story: text('A villa is only the beginning.', 'Una villa es solo el comienzo.'),
      slides: [
        { id: 'sail', title: text('Sail', 'Vela'), subtitle: text('At sea', 'En el mar'),
          imageUrlOrPath: 'catalog/branding/services/sail/a.jpg', targetServiceId: 'svc_sail' },
        { id: 'grill', title: text('Grill', 'Asador'), subtitle: text('Rooftop', 'Azotea'),
          imageUrlOrPath: 'https://img.test/grill.jpg', targetServiceId: null },
      ],
    });

    it('test_patch_storesTrimmedCopyAndSlides', async () => {
      const res = await patch({ portalContent: { ...portalContent(), welcomeModal: welcomeModal() } });

      expect(res.status).toBe(200);
      const stored = res.body.data.portalContent.welcomeModal;
      expect(stored).toMatchObject({ enabled: true, eyebrow: text('MORE THAN A STAY', 'MÁS QUE UNA ESTANCIA') });
      expect(stored.slides.map((s: { id: string }) => s.id)).toEqual(['sail', 'grill']);
      expect(stored.slides[1]).toMatchObject({ targetServiceId: null, externalUrl: null });
    });

    it.each([
      ['repeated slide ids', 422, { slides: [welcomeModal().slides[0], welcomeModal().slides[0]] }],
      ['a slide without image', 400, { slides: [{ ...welcomeModal().slides[0], imageUrlOrPath: '' }] }],
      ['too many slides', 400, { slides: Array.from({ length: 13 }, (_, i) => ({ ...welcomeModal().slides[0], id: `s${i}` })) }],
      ['a non-boolean enabled', 400, { enabled: 'yes' }],
    ])('test_patch_rejects_%s', async (_label, status, override) => {
      const res = await patch({ portalContent: { ...portalContent(), welcomeModal: { ...welcomeModal(), ...override } } });
      expect(res.status).toBe(status);
    });

    it('test_guestStayView_resolvesTheModalSlideImages', async () => {
      await patch({ portalContent: { ...portalContent(), welcomeModal: welcomeModal() } });
      const guest = await createStay();

      const modal = (await request(t.server()).get(guest)).body.data.portal.welcomeModal;

      expect(modal).toMatchObject({ enabled: true, headline: text('Welcome, {firstName}', 'Bienvenida, {firstName}') });
      const [stored, external] = modal.slides;
      expect(stored.imageUrl).toMatch(/catalog\/branding\/services\/sail\/a\.jpg$/);
      expect(external.imageUrl).toBe('https://img.test/grill.jpg');
      expect(stored).not.toHaveProperty('imageUrlOrPath');
    });

    it('test_patch_storesThePackageCopy_andTheGuestViewCarriesIt', async () => {
      const packageCopy = { eyebrow: text(' YOUR PACKAGE ', 'TU PAQUETE'), headline: text('All set, {firstName}', 'Todo listo'), story: text('', '') };
      const res = await patch({ portalContent: { ...portalContent(), welcomeModal: { ...welcomeModal(), packageCopy } } });

      expect(res.status).toBe(200);
      expect(res.body.data.portalContent.welcomeModal.packageCopy).toEqual({
        eyebrow: text('YOUR PACKAGE', 'TU PAQUETE'), headline: text('All set, {firstName}', 'Todo listo'), story: text('', ''),
      });
      const guest = await createStay();
      const modal = (await request(t.server()).get(guest)).body.data.portal.welcomeModal;
      expect(modal.packageCopy.eyebrow).toEqual(text('YOUR PACKAGE', 'TU PAQUETE'));
    });

    it('test_guestStayView_storedModalWithoutPackageCopy_readsEmpty', async () => {
      await patch({ portalContent: { ...portalContent(), welcomeModal: welcomeModal() } });
      const guest = await createStay();
      const modal = (await request(t.server()).get(guest)).body.data.portal.welcomeModal;
      expect(modal.packageCopy).toEqual({ eyebrow: text('', ''), headline: text('', ''), story: text('', '') });
    });

    it('test_patchWithoutTheModal_disablesIt', async () => {
      await patch({ portalContent: { ...portalContent(), welcomeModal: welcomeModal() } });
      const res = await patch({ portalContent: portalContent() });
      expect(res.body.data.portalContent.welcomeModal).toMatchObject({ enabled: false, slides: [] });
    });
  });

  it('test_guestStayView_unconfiguredPortal_isEmptyNotInvented', async () => {
    const guest = await createStay();
    const portal = (await request(t.server()).get(guest)).body.data.portal;
    expect(portal.welcomeTitle).toEqual(text('', ''));
    expect(portal.heroImageUrl).toBeNull();
    expect(portal.featuredSlides).toEqual([]);
    expect(portal.welcomeModal).toMatchObject({ enabled: false, slides: [] });
    expect(portal.stayTimes).toEqual({ checkInTime: null, checkOutTime: null });
  });
});
