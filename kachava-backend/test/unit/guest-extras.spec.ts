import {
  assertPetsFitPolicy,
  celebrationLine,
  normalizeCelebration,
  normalizePets,
  petsLine,
} from '../../src/domain/stays/guest-extras';

const policy = { maxPets: 2, petsMaxCombinedLbs: 20 };

describe('celebration', () => {
  it('test_isTrimmed_andReadsAsOneLineForStaff', () => {
    const c = normalizeCelebration({ type: 'BIRTHDAY', date: '2026-12-20', honoree: ' Ana ', note: ' Chocolate cake ' });
    expect(c).toEqual({ type: 'BIRTHDAY', date: '2026-12-20', honoree: 'Ana', note: 'Chocolate cake' });
    expect(celebrationLine(c)).toBe('Birthday · 2026-12-20 · for Ana · Chocolate cake');
  });

  it('test_none_clearsEverything_andHasNoLine', () => {
    const c = normalizeCelebration({ type: 'NONE', date: '2026-12-20', honoree: 'Ana', note: 'x' });
    expect(c).toEqual({ type: 'NONE', date: null, honoree: '', note: '' });
    expect(celebrationLine(c)).toBe('');
    expect(celebrationLine(undefined)).toBe('');
  });

  it('test_anInvalidDate_isRejected', () => {
    expect(() => normalizeCelebration({ type: 'ANNIVERSARY', date: '2026-02-30' })).toThrow('Invalid celebration date');
  });
});

describe('pets', () => {
  const dog = { species: 'DOG' as const, name: ' Luna ', weightLbs: 12 };

  it('test_travellingWithPets_isTrimmed_andReadsAsOneLine', () => {
    const p = normalizePets({ travelling: true, pets: [dog, { species: 'CAT', name: 'Mia', weightLbs: 6 }], note: ' Shy ' });
    expect(p.pets[0].name).toBe('Luna');
    expect(petsLine(p)).toBe('2 pets: Dog Luna (12 lb), Cat Mia (6 lb) · Shy');
  });

  it('test_notTravelling_dropsThePets', () => {
    const p = normalizePets({ travelling: false, pets: [dog], note: 'x' });
    expect(p).toEqual({ travelling: false, pets: [], note: '' });
    expect(petsLine(p)).toBe('No pets');
    expect(petsLine(undefined)).toBe('');
  });

  it('test_travellingWithoutAnyPet_isRejected', () => {
    expect(() => normalizePets({ travelling: true, pets: [] })).toThrow('Add at least one pet');
  });

  it('test_thePetPolicy_isEnforced', () => {
    const three = normalizePets({ travelling: true, pets: [dog, dog, dog] });
    expect(() => assertPetsFitPolicy(three, policy)).toThrow('At most 2 pets');
    const heavy = normalizePets({ travelling: true, pets: [dog, { ...dog, weightLbs: 9 }] });
    expect(() => assertPetsFitPolicy(heavy, policy)).toThrow('20 lb combined');
    expect(() => assertPetsFitPolicy(normalizePets({ travelling: true, pets: [dog] }), policy)).not.toThrow();
  });
});
