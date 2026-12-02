import { LocalizedText } from '../../domain/catalog/catalog.models';
import { CreateItemDto } from '../../modules/catalog/dto/item.dto';
import { CreateServiceDto } from '../../modules/catalog/dto/service.dto';
import { CreateVillaDto } from '../../modules/villas/villa.dto';

/** A catalog service as the Command Center would create it (status is decided by the provisioner). */
export type ServiceSpec = Omit<CreateServiceDto, 'status' | 'name' | 'shortDescription'> & {
  name: LocalizedText;
  shortDescription: LocalizedText;
};

/** Items are matched by SKU inside their service. */
export type ItemSpec = Omit<CreateItemDto, 'name' | 'sku'> & { sku: string; name: LocalizedText };

export interface ProvisionedService {
  /** Stable provisioning key (slides reference services by it). */
  key: string;
  /** Older names of the same service already in a database (matched like the canonical name). */
  aliases: string[];
  service: ServiceSpec;
  items: ItemSpec[];
  /** The package inclusion covers only this item (e.g. the 60-minute massage). */
  inclusionItemSku?: string;
  /** Kept DISABLED even when it already has a cover (e.g. not yet confirmed). */
  forceDisabled?: boolean;
  /** Items come from the pre-stocking catalog file (`doc/catalog/prestocking-2027.json`). */
  prestockingItems?: boolean;
}

export type VillaSpec = CreateVillaDto & {
  bedrooms: number;
  bathrooms: number;
  areaSqFt: number;
  maxAdults: number;
  maxChildrenUnder3: number;
  highlights: LocalizedText;
};

export const t = (en: string, es: string): LocalizedText => ({ en, es });
