import { CanActivate, ExecutionContext, Injectable, UnauthorizedException } from '@nestjs/common';
import * as crypto from 'crypto';
import { resolveOptionalSecret } from '../config/runtime-secrets';

export const SYNC_TOKEN_HEADER = 'x-sync-token';

/**
 * Machine auth of `/internal/pms/sync` (Cloud Scheduler): `X-Sync-Token` must equal
 * `PMS_SYNC_TOKEN` (>= 32 chars). Without a configured token every call is rejected.
 */
@Injectable()
export class PmsSyncTokenGuard implements CanActivate {
  canActivate(context: ExecutionContext): boolean {
    const expected = resolveOptionalSecret('PMS_SYNC_TOKEN');
    const header = context.switchToHttp().getRequest<{ headers: Record<string, unknown> }>().headers[SYNC_TOKEN_HEADER];
    if (!expected || typeof header !== 'string' || !constantTimeEquals(header, expected)) {
      throw new UnauthorizedException('Invalid sync token.');
    }
    return true;
  }
}

/** Compares fixed-length digests so neither content nor length leaks through timing. */
function constantTimeEquals(given: string, expected: string): boolean {
  const digest = (value: string) => crypto.createHash('sha256').update(value).digest();
  return crypto.timingSafeEqual(digest(given), digest(expected));
}
