import { expect, test } from '@playwright/test';
import { attachErrorMonitor, readSemanticsSnapshot, waitForFlutterSemantics } from './e2e-helpers';
import { adminApi, GUEST_URL, GuestWorld, Json, prepareGuestWorld } from './guest-world';

/**
 * The first-visit welcome: enabled through the admin API, it opens once, the guest leaves it with
 * "Explore my villa portal" and a reload does not bring it back. The portal content is restored
 * afterwards so the other suites keep their unconfigured welcome.
 */
test.describe('Welcome modal (guest first visit)', () => {
  let world: GuestWorld;
  let original: Json;

  const welcome = (tag: string) => ({
    enabled: true,
    eyebrow: { en: 'MORE THAN A STAY', es: 'MÁS QUE UNA ESTANCIA' },
    headline: { en: `${tag} Welcome to Kachava Lux, {firstName}`, es: `${tag} Bienvenida, {firstName}` },
    story: { en: 'Your private villa is only the beginning.', es: 'Tu villa privada es solo el comienzo.' },
    slides: [
      {
        id: 'arrival',
        title: { en: 'Private Transportation', es: 'Transportación Privada' },
        subtitle: { en: 'A private chauffeur awaits you from landing.', es: 'Un chofer privado te espera.' },
        imageUrlOrPath: 'assets/brand/kachava-villa-hero.jpg',
        targetServiceId: null,
      },
    ],
  });

  test.beforeAll(async ({ request }) => {
    world = await prepareGuestWorld(request, 'WM');
    const api = await adminApi(request);
    original = (await api.get('/settings')).data.portalContent;
    await api.patch('/settings', { portalContent: { ...original, welcomeModal: welcome(world.tag) } });
  });

  test.afterAll(async ({ request }) => {
    const api = await adminApi(request);
    await api.patch('/settings', { portalContent: original });
  });

  test('E2E-WM01: opens once, Explore closes it and a reload keeps it closed', async ({ page }) => {
    const monitor = attachErrorMonitor(page);
    await page.setViewportSize({ width: 390, height: 844 });
    const firstName = world.guestName.split(' ')[0];

    await page.goto(`${GUEST_URL}/?guestId=${world.guestId}`);
    await waitForFlutterSemantics(page, `${world.tag} Welcome to Kachava Lux, ${firstName}`);
    await waitForFlutterSemantics(page, 'Private Transportation');
    await waitForFlutterSemantics(page, 'Personalize my stay');

    await page.getByRole('button', { name: 'Explore my villa portal' }).click();
    await expect
      .poll(async () => (await readSemanticsSnapshot(page)).includes('Personalize my stay'), { timeout: 10000 })
      .toBe(false);
    await waitForFlutterSemantics(page, world.villaName);

    await page.reload();
    await waitForFlutterSemantics(page, world.villaName);
    await page.waitForTimeout(1500); // the modal would open right after the first frame
    expect(await readSemanticsSnapshot(page)).not.toContain('Personalize my stay');
    expect(await readSemanticsSnapshot(page)).toContain('Discover your stay'); // the replay trigger

    expect(monitor.pageErrors).toEqual([]);
    expect(monitor.overflowErrors).toEqual([]);
  });
});
