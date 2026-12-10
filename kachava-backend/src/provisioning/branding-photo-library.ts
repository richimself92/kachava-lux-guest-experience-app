import * as fs from 'fs';
import * as path from 'path';
import { CatalogImageStoragePort } from '../domain/ports/repository.ports';
import { CATALOG_IMAGE_MAX_BYTES, CATALOG_IMAGE_TYPES, CatalogImageType } from '../modules/catalog/dto/upload.dto';

/** Photos the provisioner owns live here; anything else under `catalog/` was uploaded by staff. */
export const BRANDING_PHOTO_PREFIX = 'catalog/branding/';

/** The deterministic storage path of a bank photo (same file, same path: re-runs upload nothing). */
export function brandingPhotoPath(folder: string, file: string): string {
  return `${BRANDING_PHOTO_PREFIX}${folder}/${storageSafe(path.basename(file))}`;
}

/** Bank file names may hold spaces or parentheses; storage segments only take [A-Za-z0-9._-]. */
function storageSafe(name: string): string {
  return name.replace(/[^A-Za-z0-9._-]+/g, '-').replace(/-+(\.[^.]+)$/, '$1');
}

/** Stock placeholders of the demo catalog (not Kachava photography): the bank may replace them. */
export const PLACEHOLDER_PHOTO_PREFIX = 'catalog/services/demo-';

/** Images the provisioner may (re)place: its own bank uploads and the demo placeholders. */
export const isBrandingPhoto = (storagePath: string | null | undefined): boolean =>
  !!storagePath && (storagePath.startsWith(BRANDING_PHOTO_PREFIX) || storagePath.startsWith(PLACEHOLDER_PHOTO_PREFIX));

/** Where the provisioner reads bank photos from and sends them to. */
export interface PhotoLibrary {
  /** Why [file] cannot be uploaded (missing, too large, not an image), or null. */
  problem(file: string): string | null;
  upload(file: string, storagePath: string): Promise<void>;
}

const CONTENT_TYPES = Object.fromEntries(
  Object.entries(CATALOG_IMAGE_TYPES).map(([type, ext]) => [ext, type]),
) as Record<string, CatalogImageType>;
CONTENT_TYPES.jpeg = 'image/jpeg';

const contentTypeOf = (file: string): CatalogImageType | undefined =>
  CONTENT_TYPES[path.extname(file).slice(1).toLowerCase()];

/** The photo bank on disk, uploaded through the same signed URLs as the Command Center. */
export class LocalPhotoLibrary implements PhotoLibrary {
  constructor(
    private readonly root: string,
    private readonly storage: CatalogImageStoragePort,
    private readonly fetchFn: typeof fetch = fetch,
  ) {}

  problem(file: string): string | null {
    const full = path.join(this.root, file);
    if (!contentTypeOf(file)) return `${file} is not a JPEG, PNG or WebP image`;
    if (!fs.existsSync(full)) return `${file} not found in ${this.root}`;
    const stats = fs.statSync(full);
    if (!stats.isFile()) return `${file} is not a file`;
    if (stats.size > CATALOG_IMAGE_MAX_BYTES) return `${file} is larger than 5 MB`;
    return null;
  }

  async upload(file: string, storagePath: string): Promise<void> {
    const contentType = contentTypeOf(file) as CatalogImageType;
    const body = fs.readFileSync(path.join(this.root, file));
    const ticket = await this.storage.signUpload({ path: storagePath, contentType, maxBytes: CATALOG_IMAGE_MAX_BYTES });
    const response = await this.fetchFn(ticket.uploadUrl, { method: ticket.method, headers: ticket.headers, body });
    if (!response.ok) throw new Error(`Upload of ${file} to ${storagePath} failed: HTTP ${response.status}`);
  }
}
