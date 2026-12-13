/**
 * One comparable key for villa, category and Cloudbeds room names: accents, apostrophes
 * (' ’ ‘ ´ ` ʼ), dashes, spaces and punctuation removed, lower case. So `K’uhul -101`, `Kuhul-101`
 * and `K'uhul 101` are the same key (`kuhul101`).
 */
export function inventoryKey(value: string | null | undefined): string {
  return (value ?? '')
    .normalize('NFKD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]/g, '');
}

/** The villa number in a name (`Villa 101`, `Ka’an - 107` -> 101 / 107), or null. */
export function villaNumberOf(value: string | null | undefined): number | null {
  const match = /(\d{3})(?!.*\d)/.exec(value ?? '');
  return match ? Number(match[1]) : null;
}
