import {
  OFFICIAL_VILLAS,
  occupancyProblems,
  VILLA_CATEGORY_PRESETS,
  villaCategoryPreset,
} from '../../src/domain/villas/villa-policy';

describe('villa category presets (8 villas, 3 official Cloudbeds categories)', () => {
  it('test_presets_matchTheOfficialInventory', () => {
    const summary = VILLA_CATEGORY_PRESETS.map((p) => [p.category, p.name, p.villaCount, p.bedrooms, p.maxAdults, p.maxChildrenUnder3]);
    expect(summary).toEqual([
      ['KUHUL', 'Villa K’uhul — Divine', 2, 3, 6, 2],
      ['NAAY', 'Villa Náay — Dream', 4, 3, 6, 2],
      ['KAAN', 'Villa Ka’an — Heaven', 2, 3, 6, 2],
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

  it('test_officialVillas_101to108_byCategory', () => {
    expect(OFFICIAL_VILLAS.map((v) => [v.number, v.category, v.cloudbedsRoomName])).toEqual([
      [101, 'KUHUL', 'K’uhul -101'], [102, 'KUHUL', 'K’uhul -102'],
      [103, 'NAAY', 'Náay-103'], [104, 'NAAY', 'Náay-104'], [105, 'NAAY', 'Náay-105'], [106, 'NAAY', 'Náay-106'],
      [107, 'KAAN', 'Ka’an - 107'], [108, 'KAAN', 'Ka’an - 108'],
    ]);
    for (const preset of VILLA_CATEGORY_PRESETS) {
      expect(OFFICIAL_VILLAS.filter((v) => v.category === preset.category)).toHaveLength(preset.villaCount);
    }
  });

  it('test_villaCategoryPreset_findsByCodeOrName_anySpellingOfTheApostrophe', () => {
    expect(villaCategoryPreset('KUHUL')?.name).toBe('Villa K’uhul — Divine');
    expect(villaCategoryPreset("Villa K'uhul — Divine")?.category).toBe('KUHUL');
    expect(villaCategoryPreset('villa naay - dream')?.category).toBe('NAAY');
    expect(villaCategoryPreset('Ka´an')?.category).toBe('KAAN');
    expect(villaCategoryPreset('Kuhul')?.category).toBe('KUHUL');
    expect(villaCategoryPreset('Ocean Villa')).toBeNull();
  });

  it('test_retiredVipCategories_haveNoPreset_soStoredVillasKeepTheirValues', () => {
    expect(villaCategoryPreset('KAAN_VIP')).toBeNull();
    expect(villaCategoryPreset('Ka’an VIP')).toBeNull();
    expect(villaCategoryPreset('Náay VIP')).toBeNull();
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
