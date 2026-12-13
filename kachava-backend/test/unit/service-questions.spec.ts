import {
  answerProblems,
  answerSummary,
  itemTimeProblem,
  questionProblems,
  ServiceQuestion,
} from '../../src/domain/catalog/service-questions';

const t = (en: string) => ({ en, es: en });
const q = (over: Partial<ServiceQuestion> & Pick<ServiceQuestion, 'id' | 'type'>): ServiceQuestion => ({
  label: t(over.id), options: [], perGuest: false, required: true, showIf: null, ...over,
});

/** The golf proposal in short: holes per booking; rental and its details per player. */
const GOLF: ServiceQuestion[] = [
  q({ id: 'handicap', type: 'TEXT', perGuest: true, required: false }),
  q({ id: 'rental', type: 'YES_NO', perGuest: true }),
  q({ id: 'hand', type: 'CHOICE', perGuest: true, options: [{ id: 'right', label: t('Right') }, { id: 'left', label: t('Left') }],
    showIf: { questionId: 'rental', equals: 'true' } }),
  q({ id: 'height', type: 'NUMBER', perGuest: true, required: false, showIf: { questionId: 'rental', equals: 'true' } }),
];

describe('questionProblems (admin configuration)', () => {
  it('test_validProposal_hasNoProblems', () => {
    expect(questionProblems(GOLF)).toEqual([]);
  });

  it('test_duplicateIds_choiceWithoutOptions_andUnknownCondition_areReported', () => {
    expect(questionProblems([
      q({ id: 'a', type: 'TEXT' }),
      q({ id: 'a', type: 'TEXT' }),
      q({ id: 'b', type: 'CHOICE' }),
      q({ id: 'c', type: 'TEXT', showIf: { questionId: 'zzz', equals: 'x' } }),
    ])).toEqual([
      'question id "a" is repeated',
      'question "b" needs at least one option',
      'question "c" depends on an unknown or later question "zzz"',
    ]);
  });

  it('test_aBookingQuestionCannotDependOnAPerGuestOne', () => {
    expect(questionProblems([
      q({ id: 'rental', type: 'YES_NO', perGuest: true }),
      q({ id: 'clubs', type: 'TEXT', showIf: { questionId: 'rental', equals: 'true' } }),
    ])).toEqual(['question "clubs" is asked once per booking and cannot depend on the per-guest question "rental"']);
  });
});

describe('answerProblems (guest booking)', () => {
  const player = (over: Record<string, unknown>) => ({ rental: false, ...over });

  it('test_completeAnswers_forEveryPlayer_areAccepted', () => {
    expect(answerProblems(GOLF, 2, {}, [player({ handicap: '12' }), player({ rental: true, hand: 'left' })])).toEqual([]);
  });

  it('test_oneAnswerSetPerPlayer_isRequired', () => {
    expect(answerProblems(GOLF, 2, {}, [player({})])).toEqual(['answers are needed for each of the 2 guests']);
  });

  it('test_requiredAnswer_onlyWhenItsConditionHolds', () => {
    expect(answerProblems(GOLF, 1, {}, [player({ rental: true })])).toEqual(['guest 1: "hand" is required']);
    expect(answerProblems(GOLF, 1, {}, [player({ rental: false })])).toEqual([]);
  });

  it('test_wrongTypesAndUnknownOptions_areRejected', () => {
    expect(answerProblems(GOLF, 1, {}, [{ rental: 'yes' }])).toEqual(['guest 1: "rental" must be yes or no']);
    expect(answerProblems(GOLF, 1, {}, [{ rental: true, hand: 'middle', height: 'tall' }])).toEqual([
      'guest 1: "hand" must be one of right, left',
      'guest 1: "height" must be a number',
    ]);
  });

  it('test_answersToUnknownOrHiddenQuestions_areRejected', () => {
    expect(answerProblems(GOLF, 1, { foo: 'x' }, [player({ hand: 'left' })])).toEqual([
      '"foo" is not a question of this service',
      'guest 1: "hand" does not apply',
    ]);
  });

  it('test_multiChoiceAndTextLimits', () => {
    const qs = [
      q({ id: 'rooms', type: 'MULTI_CHOICE', options: [{ id: 'm', label: t('M') }, { id: 'q1', label: t('Q1') }] }),
      q({ id: 'note', type: 'TEXT', required: false }),
    ];
    expect(answerProblems(qs, 1, { rooms: ['m', 'q1'] }, [])).toEqual([]);
    expect(answerProblems(qs, 1, { rooms: [] }, [])).toEqual(['"rooms" is required']);
    expect(answerProblems(qs, 1, { rooms: ['x'], note: 'a'.repeat(301) }, [])).toEqual([
      '"rooms" must only hold m, q1',
      '"note" is too long (300 characters max)',
    ]);
  });
});

describe('answerSummary (staff)', () => {
  it('test_readsAsOneLinePerScope_withOptionLabels', () => {
    expect(answerSummary(GOLF, {}, [{ handicap: '12', rental: false }, { rental: true, hand: 'left', height: 140 }])).toBe(
      'Guest 1: handicap 12 · rental No\nGuest 2: rental Yes · hand Left · height 140',
    );
  });

  it('test_noQuestions_isEmpty', () => {
    expect(answerSummary([], {}, [])).toBe('');
  });
});

describe('itemTimeProblem', () => {
  const item = { name: t('18 holes · Afternoon'), timeWindow: { start: '14:00', end: '16:00' } };

  it('test_slotInsideTheOptionWindow_isFine', () => {
    expect(itemTimeProblem(item, '14:00')).toBeNull();
    expect(itemTimeProblem(item, '16:00')).toBeNull();
    expect(itemTimeProblem({ name: t('9 holes'), timeWindow: null }, '18:20')).toBeNull();
  });

  it('test_slotOutsideTheOptionWindow_isReported', () => {
    expect(itemTimeProblem(item, '16:20')).toBe('18 holes · Afternoon is only available from 14:00 to 16:00');
  });
});
