import { ForbiddenException, Inject, Injectable, UnauthorizedException } from '@nestjs/common';
import { resolveRealtimeAdminChannel } from '../../common/config/realtime-channels';
import { FirebaseIdTokenVerifier, MICROSOFT_PROVIDER } from '../../common/services/firebase-id-token.verifier';
import { SecurityTokenService } from '../../common/services/security-token.service';
import { StaffMember } from '../../domain/models/domain.models';
import {
  STAFF_REPOSITORY_PORT,
  STAFF_ROSTER_REPOSITORY_PORT,
  StaffRepositoryPort,
  StaffRosterRepositoryPort,
} from '../../domain/ports/repository.ports';

export interface StaffSession {
  token: string;
  staff: StaffMember;
  realtime: { adminChannel: string };
}

/**
 * Command Center sign-in with a Kachava Microsoft 365 account (ADR-014): the Firebase ID token of a
 * Microsoft sign-in is exchanged for a staff session. Only active members of Settings › Staff get
 * one, with their own role; the Firebase uid is linked on the first sign-in so a later email change
 * keeps working.
 */
@Injectable()
export class StaffSignInService {
  constructor(
    @Inject(STAFF_REPOSITORY_PORT) private readonly staff: StaffRepositoryPort,
    @Inject(STAFF_ROSTER_REPOSITORY_PORT) private readonly roster: StaffRosterRepositoryPort,
    private readonly verifier: FirebaseIdTokenVerifier,
    private readonly tokens: SecurityTokenService,
  ) {}

  async signInWithMicrosoft(idToken: string): Promise<StaffSession> {
    const identity = await this.verifier.verify(idToken);
    if (!identity || identity.signInProvider !== MICROSOFT_PROVIDER || !identity.email) {
      throw new UnauthorizedException('Sign in with your Kachava Microsoft account.');
    }
    const member = (await this.staff.findByFirebaseUid(identity.uid)) ?? (await this.staff.findByEmail(identity.email));
    if (!member || !member.isActive) {
      throw new ForbiddenException(
        'Your account is not registered as Kachava staff. Ask a HOST_ADMIN to add you in Settings › Staff.',
      );
    }
    const linked = member.firebaseUid === identity.uid
      ? member
      : await this.roster.update(member.staffId, (current) => ({ ...current, firebaseUid: identity.uid }));
    return {
      token: this.tokens.issueStaffToken(linked),
      staff: linked,
      realtime: { adminChannel: resolveRealtimeAdminChannel() },
    };
  }
}
