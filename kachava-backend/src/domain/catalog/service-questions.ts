import { LocalizedText, TimeSlot } from './catalog.models';

/**
 * Extra questions a service asks when it is booked (golf club rental, the bedroom for a pillow...).
 * Configured per service in the Command Center; answers live in the booking's
 * `metadata.answers` (once per booking) and `metadata.guestAnswers` (one map per guest).
 */
export const QUESTION_TYPES = ['YES_NO', 'CHOICE', 'MULTI_CHOICE', 'NUMBER', 'TEXT'] as const;
export type QuestionType = (typeof QUESTION_TYPES)[number];

export const QUESTION_ID_PATTERN = /^[a-z][a-z0-9_]{0,39}$/;
export const MAX_SERVICE_QUESTIONS = 20;
export const MAX_ANSWER_TEXT = 300;

export interface QuestionOption {
  id: string;
  label: LocalizedText;
  /** Offered only in villas with at least this many bedrooms (null = always). */
  minVillaBedrooms?: number | null;
  /** One explanatory line under the option (absent = none). */
  help?: LocalizedText | null;
}

export interface ServiceQuestion {
  id: string;
  label: LocalizedText;
  type: QuestionType;
  options: QuestionOption[];
  /** Asked once for each guest in the party instead of once per booking. */
  perGuest: boolean;
  /** Helper text under the question (absent = none). */
  help?: LocalizedText | null;
  required: boolean;
  /** Asked only when an earlier question's answer equals `equals` ("true"/"false" for yes/no). */
  showIf: { questionId: string; equals: string } | null;
}

export type AnswerMap = Record<string, unknown>;

const NEEDS_OPTIONS = new Set<QuestionType>(['CHOICE', 'MULTI_CHOICE']);

function conditionProblem(question: ServiceQuestion, earlier: ServiceQuestion[]): string | null {
  const ref = question.showIf?.questionId;
  if (!ref) return null;
  const parent = earlier.find((e) => e.id === ref);
  if (!parent) return `question "${question.id}" depends on an unknown or later question "${ref}"`;
  if (parent.perGuest && !question.perGuest) {
    return `question "${question.id}" is asked once per booking and cannot depend on the per-guest question "${ref}"`;
  }
  return null;
}

/** Problems with a service's question setup (admin save). */
export function questionProblems(questions: ServiceQuestion[]): string[] {
  const problems: string[] = [];
  questions.forEach((question, index) => {
    if (questions.findIndex((other) => other.id === question.id) !== index) {
      problems.push(`question id "${question.id}" is repeated`);
      return;
    }
    if (NEEDS_OPTIONS.has(question.type) && question.options.length === 0) {
      problems.push(`question "${question.id}" needs at least one option`);
    }
    const condition = conditionProblem(question, questions.slice(0, index));
    if (condition) problems.push(condition);
  });
  return problems;
}

const isBlank = (value: unknown) =>
  value === undefined || value === null || value === '' || (Array.isArray(value) && value.length === 0);

/** Whether `question` applies given the answers in scope (booking answers + this guest's). */
function applies(question: ServiceQuestion, scope: AnswerMap): boolean {
  if (!question.showIf) return true;
  return String(scope[question.showIf.questionId]) === question.showIf.equals;
}

function valueProblem(question: ServiceQuestion, value: unknown): string | null {
  const ids = question.options.map((o) => o.id);
  switch (question.type) {
    case 'YES_NO':
      return typeof value === 'boolean' ? null : 'must be yes or no';
    case 'NUMBER':
      return typeof value === 'number' && Number.isFinite(value) ? null : 'must be a number';
    case 'TEXT':
      if (typeof value !== 'string') return 'must be text';
      return value.length > MAX_ANSWER_TEXT ? `is too long (${MAX_ANSWER_TEXT} characters max)` : null;
    case 'CHOICE':
      return typeof value === 'string' && ids.includes(value) ? null : `must be one of ${ids.join(', ')}`;
    case 'MULTI_CHOICE':
      return Array.isArray(value) && value.every((v) => ids.includes(v)) ? null : `must only hold ${ids.join(', ')}`;
  }
}

/** Problems of one answer map against the questions of its scope. */
function scopeProblems(questions: ServiceQuestion[], answers: AnswerMap, context: AnswerMap, prefix: string): string[] {
  const problems: string[] = [];
  const scope = { ...context, ...answers };
  for (const key of Object.keys(answers)) {
    if (!questions.some((question) => question.id === key)) problems.push(`${prefix}"${key}" is not a question of this service`);
  }
  for (const question of questions) {
    const value = answers[question.id];
    if (!applies(question, scope)) {
      if (!isBlank(value)) problems.push(`${prefix}"${question.id}" does not apply`);
      continue;
    }
    if (isBlank(value)) {
      if (question.required) problems.push(`${prefix}"${question.id}" is required`);
      continue;
    }
    const problem = valueProblem(question, value);
    if (problem) problems.push(`${prefix}"${question.id}" ${problem}`);
  }
  return problems;
}

/** Problems with a guest's answers: booking-level once, per-guest once for each of `partySize` guests. */
export function answerProblems(
  questions: ServiceQuestion[], partySize: number, answers: AnswerMap, guestAnswers: AnswerMap[],
): string[] {
  const bookingQs = questions.filter((question) => !question.perGuest);
  const guestQs = questions.filter((question) => question.perGuest);
  const problems = scopeProblems(bookingQs, answers, {}, '');
  if (guestQs.length === 0) return problems;
  if (guestAnswers.length !== partySize) return [...problems, `answers are needed for each of the ${partySize} guests`];
  guestAnswers.forEach((guest, index) => problems.push(...scopeProblems(guestQs, guest, answers, `guest ${index + 1}: `)));
  return problems;
}

function display(question: ServiceQuestion, value: unknown): string {
  const label = (id: unknown) => question.options.find((o) => o.id === id)?.label.en ?? String(id);
  if (typeof value === 'boolean') return value ? 'Yes' : 'No';
  if (Array.isArray(value)) return value.map(label).join(', ');
  return question.type === 'CHOICE' ? label(value) : String(value);
}

function line(questions: ServiceQuestion[], answers: AnswerMap): string {
  return questions
    .filter((question) => !isBlank(answers[question.id]))
    .map((question) => `${question.label.en} ${display(question, answers[question.id])}`)
    .join(' · ');
}

/** Staff-facing summary in English: booking answers, then one line per guest. */
export function answerSummary(questions: ServiceQuestion[], answers: AnswerMap, guestAnswers: AnswerMap[]): string {
  const bookingLine = line(questions.filter((question) => !question.perGuest), answers);
  const guestQs = questions.filter((question) => question.perGuest);
  const guestLines = guestAnswers
    .map((guest, index) => ({ index, text: line(guestQs, guest) }))
    .filter((entry) => entry.text)
    .map((entry) => `Guest ${entry.index + 1}: ${entry.text}`);
  return [bookingLine, ...guestLines].filter(Boolean).join('\n');
}

/** An option limited to some start times (e.g. 18 holes in the afternoon only until 16:00). */
export function itemTimeProblem(item: { name: LocalizedText; timeWindow?: TimeSlot | null }, slot: string): string | null {
  const window = item.timeWindow;
  if (!window || (slot >= window.start && slot <= window.end)) return null;
  return `${item.name.en} is only available from ${window.start} to ${window.end}`;
}
