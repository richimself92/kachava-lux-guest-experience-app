import {
  occupancyProblems,
  VILLA_CATEGORY_PRESETS,
  villaCategoryPreset,
} from '../../src/domain/villas/villa-policy';

describe('villa category presets (8 villas, 4 configurations)', () => {
  it('test_presets_matchTheAuthoritativeInventory', () => {
    const summary = VILLA_CATEGORY_PRESETS.map((p) => [p.category, p.villaCount, p.bedrooms, p.maxAdults, p.maxChildrenUnder3]);
    expect(summary).toEqual([
      ['KAAN', 2, 3, 6, 2],
      ['KAAN_VIP', 1, 2, 4, 2],
      ['KUHUL', 3, 3, 6, 2],
      ['NAAY', 2, 3, 6, 2],
    ]);
    expect(VILLA_CATEGORY_PRESETS.reduce((sum, p) => sum + p.villaCount, 0)).toBe(8);
    for (const preset of VILLA_CATEGORY_PRESETS) {
      expect(preset.bathrooms).toBe(3.5);
      expect(preset.areaSqFt).toBe(2560);
      expect(preset.capacity).toBe(preset.maxAdults + preset.maxChildrenUnder3);
      expect(preset.highlights.en).not.toBe('');
      expect(preset.highlights.es).not.toBe('');
    }
  });

  it('test_villaCategoryPreset_findsByCode_nullForFreeText', () => {
    expect(villaCategoryPreset('KAAN_VIP')?.name).toBe('Ka’an VIP');
    expect(villaCategoryPreset('NAAY_VIP')).toBeNull();
    expect(villaCategoryPreset('Ocean Villa')).toBeNull();
  });
});

describe('occupancyProblems', () => {
  const kaan = { name: 'Ka’an 1', capacity: 8, maxAdults: 6, maxChildrenUnder3: 2 };
  const vip = { name: 'Ka’an VIP', capacity: 6, maxAdults: 4, maxChildrenUnder3: 2 };

  it('test_withinPolicy_hasNoProblems', () => {
    expect(occupancyProblems(kaan, { adults: 6, childrenUnder3: 2 })).toEqual([]);
    expect(occupancyProblems(vip, { adults: 4, childrenUnder3: 2 })).toEqual([]);
  });

  it('test_tooManyAdultsOrInfants_areReported', () => {
    expect(occupancyProblems(vip, { adults: 5, childrenUnder3: 0 })).toEqual(['Ka’an VIP hosts at most 4 adults']);
    expect(occupancyProblems(kaan, { adults: 2, childrenUnder3: 3 })).toEqual([
      'Ka’an 1 hosts at most 2 children under 3',
    ]);
  });

  it('test_villaWithoutPolicy_fallsBackToCapacity', () => {
    const legacy = { name: 'Legacy', capacity: 4 };
    expect(occupancyProblems(legacy, { adults: 4, childrenUnder3: 0 })).toEqual([]);
    expect(occupancyProblems(legacy, { adults: 4, childrenUnder3: 1 })).toEqual(['Legacy hosts at most 4 guests']);
  });

  it('test_atLeastOneAdult', () => {
    expect(occupancyProblems(kaan, { adults: 0, childrenUnder3: 1 })).toEqual(['A stay needs at least 1 adult']);
  });
});
