import { Inject, Injectable } from '@nestjs/common';
import {
  SERVICE_REPOSITORY_PORT,
  ServiceRepositoryPort,
  STAY_REPOSITORY_PORT,
  StayRepositoryPort,
  TASK_REPOSITORY_PORT,
  TaskRepositoryPort,
} from '../../domain/ports/repository.ports';
import { OPEN_STAY_STATUSES } from '../../domain/stays/open-requests';
import { OPEN_TASK_STATUSES } from '../../domain/tasks/task.models';

/** What still points at a staff member and would keep routing work to them if they were deleted. */
export interface StaffAssignmentCounts {
  openTasks: number;
  services: number;
  openStays: number;
}

function plural(count: number, noun: string): string {
  return `${count} ${noun}${count === 1 ? '' : 's'}`;
}

/** "1 open task, 2 services" for the 409 message; empty when nothing is assigned. */
export function describeAssignments(counts: StaffAssignmentCounts): string {
  return [
    counts.openTasks ? plural(counts.openTasks, 'open task') : '',
    counts.services ? plural(counts.services, 'service') : '',
    counts.openStays ? plural(counts.openStays, 'open stay') : '',
  ].filter(Boolean).join(', ');
}

/**
 * Live references to a staff member: open tasks they own, catalog services they are responsible for
 * (new requests get routed to them) and open stays they host. Closed history keeps its name snapshot.
 */
@Injectable()
export class StaffAssignments {
  constructor(
    @Inject(TASK_REPOSITORY_PORT) private readonly tasks: TaskRepositoryPort,
    @Inject(SERVICE_REPOSITORY_PORT) private readonly services: ServiceRepositoryPort,
    @Inject(STAY_REPOSITORY_PORT) private readonly stays: StayRepositoryPort,
  ) {}

  async countFor(staffId: string): Promise<StaffAssignmentCounts> {
    const [openTasks, services, openStays] = await Promise.all([
      this.countOpenTasks(staffId),
      this.countServices(staffId),
      this.countOpenStays(staffId),
    ]);
    return { openTasks, services, openStays };
  }

  private async countOpenTasks(staffId: string): Promise<number> {
    const totals = await Promise.all(
      OPEN_TASK_STATUSES.map(async (status) => {
        const page = await this.tasks.page({ ownerStaffId: staffId, status, page: 1, pageSize: 1, direction: 'asc' });
        return page.meta.total;
      }),
    );
    return totals.reduce((sum, n) => sum + n, 0);
  }

  private async countServices(staffId: string): Promise<number> {
    const services = await this.services.list();
    return services.filter((s) => s.operation?.responsibleStaffId === staffId).length;
  }

  private async countOpenStays(staffId: string): Promise<number> {
    const stays = await this.stays.listStaysByStatuses(OPEN_STAY_STATUSES);
    return stays.filter((stay) => stay.hostInfo?.staffId === staffId).length;
  }
}
