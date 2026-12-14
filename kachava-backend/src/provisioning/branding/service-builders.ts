import { LocalizedText, PackageInclusion } from '../../domain/catalog/catalog.models';
import { ReservationSource } from '../../domain/stays/reservation-source';
import { ItemSpec, ProvisionedService, ServiceSpec, t } from './branding.types';

type Text = [string, string];

export const tx = (pair: Text): LocalizedText => t(pair[0], pair[1]);

/** Priced by the Resort Host per request (no invented prices). */
export const onRequest = (note: Text = ['', '']) =>
  ({ mode: 'ON_REQUEST', amount: null, chargeToFolio: true, note: tx(note) }) as const;

export const included = (note: Text = ['', '']) =>
  ({ mode: 'INCLUDED', amount: null, chargeToFolio: false, note: tx(note) }) as const;

/** Each item carries its own price. */
export const byItem = (note: Text = ['', '']) =>
  ({ mode: 'FIXED', amount: null, chargeToFolio: true, note: tx(note) }) as const;

/** Included for stays from `source` (ADR-015). */
export function inclusion(
  source: ReservationSource,
  quantity: number,
  extra: Partial<Omit<PackageInclusion, 'source' | 'quantity'>> = {},
): PackageInclusion {
  return { source, quantity, perNight: false, choiceGroup: null, choiceOption: null, itemId: null, ...extra };
}

/** VPO "bespoke choice": golf OR massages. */
export const bespokeChoice = (option: 'GOLF' | 'MASSAGE', quantity: number) =>
  inclusion('DIRECT_VPO', quantity, { choiceGroup: 'BESPOKE_CHOICE', choiceOption: option });

export const item = (sku: string, name: Text, priceUSD: number | null, order: number): ItemSpec => ({
  sku, name: tx(name), priceUSD, order,
});

interface ServiceInput {
  key: string;
  aliases?: string[];
  name: Text;
  short: Text;
  description?: Text;
  order: number;
  items?: ItemSpec[];
  inclusionItemSku?: string;
  forceDisabled?: boolean;
  prestockingItems?: boolean;
}

/** One provisioned service; [spec] carries the kind, section, pricing and kind block. */
export function service(input: ServiceInput, spec: Omit<ServiceSpec, 'name' | 'shortDescription'>): ProvisionedService {
  return {
    key: input.key,
    aliases: input.aliases ?? [],
    service: {
      ...spec,
      name: tx(input.name),
      shortDescription: tx(input.short),
      description: tx(input.description ?? input.short),
      order: input.order,
    },
    items: input.items ?? [],
    ...(input.inclusionItemSku ? { inclusionItemSku: input.inclusionItemSku } : {}),
    ...(input.forceDisabled ? { forceDisabled: true } : {}),
    ...(input.prestockingItems ? { prestockingItems: true } : {}),
  };
}

/** Booked on a date (and time) with the party size and notes. */
export const bookingForm = { date: true, time: true, guests: true, notes: true } as const;
