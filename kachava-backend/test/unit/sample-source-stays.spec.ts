import {
  AdminApi,
  assertLocalApi,
  createSampleStays,
  samplePlan,
} from '../../src/scripts/sample-source-stays';

describe('ADR-015 sample guest links, one per reservation source', () => {
  it('test_plan_hasOneStayPerSource_onFutureDatesThatDoNotOverlap', () => {
    const plan = samplePlan('villa-1', '2026-12-14');

    expect(plan.map((p) => p.body.source)).toEqual(['OTA', 'MARKETING_AGENCY', 'DIRECT_STANDARD', 'DIRECT_VPO']);
    expect(plan[0].body).toMatchObject({ otaChannel: 'BOOKING_COM', villaId: 'villa-1', checkIn: '2027-03-14', checkOut: '2027-03-17' });
    expect(plan[1].body).toMatchObject({ agencyName: expect.any(String), checkIn: '2027-03-21' });
    for (const [i, p] of plan.slice(1).entries()) expect(p.body.checkIn > plan[i].body.checkOut).toBe(true);
  });

  it.each(['https://kachava-backend-753252020365.us-central1.run.app/api/v1', 'http://10.0.0.5:3001/api/v1'])(
    'test_refusesAnApiThatIsNotLocal_%s',
    (url) => {
      expect(() => assertLocalApi(url)).toThrow(/local/);
    },
  );

  it('test_acceptsTheLocalStack', () => {
    expect(() => assertLocalApi('http://127.0.0.1:3001/api/v1')).not.toThrow();
    expect(() => assertLocalApi('http://localhost:3001/api/v1')).not.toThrow();
  });

  function fakeApi(): AdminApi & { created: object[] } {
    const created: object[] = [];
    return {
      created,
      villas: async () => [{ villaId: 'villa-1', name: 'Villa 101' }],
      createStay: async (body) => {
        created.push(body);
        return `http://localhost:3010/?guestId=g${created.length}`;
      },
    };
  }

  it('test_dryRun_createsNothing_andListsThePlan', async () => {
    const api = fakeApi();

    const result = await createSampleStays(api, '2026-12-14', { apply: false });

    expect(api.created).toEqual([]);
    expect(result.map((r) => [r.source, r.magicLinkUrl])).toEqual([
      ['OTA', null], ['MARKETING_AGENCY', null], ['DIRECT_STANDARD', null], ['DIRECT_VPO', null],
    ]);
  });

  it('test_apply_createsTheFourStays_andReturnsTheirLinks', async () => {
    const api = fakeApi();

    const result = await createSampleStays(api, '2026-12-14', { apply: true });

    expect(api.created).toHaveLength(4);
    expect(result[3]).toEqual({ source: 'DIRECT_VPO', guestName: expect.any(String), magicLinkUrl: 'http://localhost:3010/?guestId=g4' });
  });
});
