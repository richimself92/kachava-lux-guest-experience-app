import { Inject, Injectable } from '@nestjs/common';
import * as crypto from 'crypto';
import { paginateInMemory, PaginatedResult, toListQuery } from '../../common/listing/list-query';
import { definedFields } from '../../common/validation/patch';
import { EntityConflictError, EntityNotFoundError } from '../../domain/domain-errors';
import { StaffMember } from '../../domain/models/domain.models';
import {
  CATALOG_IMAGE_STORAGE_PORT,
  CatalogImageStoragePort,
  STAFF_ROSTER_REPOSITORY_PORT,
  StaffRosterRepositoryPort,
} from '../../domain/ports/repository.ports';
import { describeAssignments, StaffAssignments } from './staff-assignments';
import { CreateStaffDto, StaffListQueryDto, UpdateStaffDto } from './staff.dto';

/** Wire shape: the staff member plus `id`, and the public URL of their photo (null when none). */
export type StaffView = StaffMember & { id: string; photoPath: string; photoUrl: string | null };

const STAFF_LIST_SPEC = {
  sortable: ['fullName', 'department', 'rbacRole', 'email'],
  defaultSort: { field: 'fullName', direction: 'asc' as const },
};
type SortableField = 'fullName' | 'department' | 'rbacRole' | 'email';


function firstName(fullName: string): string {
  return fullName.trim().split(/\s+/)[0] ?? '';
}

/**
 * Staff roster (Settings › Staff). Nothing is seeded: staff are created here and feed every owner
 * picker (tasks, Resort Host, service responsible). Emails are unique, stored lower-case.
 */
@Injectable()
export class StaffService {
  constructor(
    @Inject(STAFF_ROSTER_REPOSITORY_PORT) private readonly roster: StaffRosterRepositoryPort,
    private readonly assignments: StaffAssignments,
    @Inject(CATALOG_IMAGE_STORAGE_PORT) private readonly images: CatalogImageStoragePort,
  ) {}

  private toView = (staff: StaffMember): StaffView => {
    const photoPath = staff.photoPath ?? '';
    return { id: staff.staffId, ...staff, photoPath, photoUrl: photoPath ? this.images.publicUrl(photoPath) : null };
  };

  async list(dto: StaffListQueryDto): Promise<PaginatedResult<StaffView>> {
    const query = toListQuery(dto, STAFF_LIST_SPEC);
    const staff = await this.roster.list({
      isActive: dto.isActive,
      rbacRole: dto.rbacRole,
      department: dto.department,
    });
    const page = paginateInMemory(staff, query, {
      searchText: (s) => `${s.fullName} ${s.email} ${s.phone} ${s.role}`,
      sortValue: (s, field) => s[field as SortableField],
    });
    return new PaginatedResult(page.data.map(this.toView), page.meta);
  }

  async get(staffId: string): Promise<StaffView> {
    return this.toView(await this.require(staffId));
  }

  async create(dto: CreateStaffDto): Promise<StaffView> {
    const email = dto.email.trim().toLowerCase();
    await this.assertEmailFree(email);
    const fullName = dto.fullName.trim();
    const created = await this.roster.create({
      staffId: `staff_${crypto.randomUUID()}`,
      firebaseUid: '',
      fullName,
      shortName: firstName(fullName),
      role: dto.role?.trim() ?? '',
      department: dto.department,
      rbacRole: dto.rbacRole,
      email,
      phone: dto.phone?.trim() ?? '',
      avatarUrl: '',
      photoPath: dto.photoPath?.trim() ?? '',
      isActive: true,
    });
    return this.toView(created);
  }

  async update(staffId: string, dto: UpdateStaffDto): Promise<StaffView> {
    await this.require(staffId);
    const patch = definedFields(dto) as Partial<StaffMember>;
    if (patch.email !== undefined) {
      patch.email = patch.email.trim().toLowerCase();
      await this.assertEmailFree(patch.email, staffId);
    }
    if (patch.photoPath !== undefined) patch.photoPath = patch.photoPath.trim();
    if (patch.fullName !== undefined) {
      patch.fullName = patch.fullName.trim();
      patch.shortName = firstName(patch.fullName);
    }
    for (const field of ['phone', 'role'] as const) {
      if (patch[field] !== undefined) patch[field] = patch[field]!.trim();
    }
    return this.toView(await this.roster.update(staffId, (current) => ({ ...current, ...patch })));
  }

  /**
   * Deletes a member nothing live points at (else 409 naming what to reassign first; deactivating
   * stays available). Nobody deletes themselves. Their staff token stops resolving immediately.
   */
  async remove(staffId: string, actorStaffId: string): Promise<{ deleted: true; id: string }> {
    await this.require(staffId);
    if (staffId === actorStaffId) {
      throw new EntityConflictError('You cannot delete your own staff account.');
    }
    const assigned = describeAssignments(await this.assignments.countFor(staffId));
    if (assigned) {
      throw new EntityConflictError(`Staff member still has ${assigned}; reassign them first.`);
    }
    await this.roster.delete(staffId);
    return { deleted: true, id: staffId };
  }

  private async assertEmailFree(email: string, exceptStaffId?: string): Promise<void> {
    const holders = await this.roster.list({ email });
    if (holders.some((s) => s.staffId !== exceptStaffId)) {
      throw new EntityConflictError(`A staff member already uses ${email}.`);
    }
  }

  private async require(staffId: string): Promise<StaffMember> {
    const staff = await this.roster.findById(staffId);
    if (!staff) throw new EntityNotFoundError('Staff member', staffId);
    return staff;
  }
}
