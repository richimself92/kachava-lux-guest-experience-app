import { ProvisionedService } from './branding.types';
import { DINING_SERVICES, WELLNESS_SERVICES } from './services.dining-wellness';
import { EXPERIENCE_SERVICES } from './services.experiences';
import { IN_VILLA_SERVICES, TRANSPORTATION_SERVICES } from './services.transport-villa';

/** The master branding service catalog (EN + ES), section by section. */
export const BRANDING_SERVICES: ProvisionedService[] = [
  ...TRANSPORTATION_SERVICES,
  ...IN_VILLA_SERVICES,
  ...DINING_SERVICES,
  ...WELLNESS_SERVICES,
  ...EXPERIENCE_SERVICES,
];
