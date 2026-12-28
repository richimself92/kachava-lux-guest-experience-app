import { stayHoursProblem } from '../../src/domain/stays/stay-hours';

describe('stayHoursProblem (bookings fall between check-in and check-out)', () => {
  const stay = { checkInDate: '2026-12-30', checkOutDate: '2027-01-03' };
  const hours = { checkInTime: '15:00', checkOutTime: '11:00' };

  it('rejects a slot on the arrival day before check-in', () => {
    expect(stayHoursProblem('2026-12-30', '09:00', stay, hours))
      .toBe('Your stay starts at 15:00 on 2026-12-30; please choose a later time or another day');
  });

  it('accepts a slot on the arrival day from check-in on', () => {
    expect(stayHoursProblem('2026-12-30', '15:00', stay, hours)).toBeNull();
  });

  it('accepts the departure morning before check-out and rejects check-out time onwards', () => {
    expect(stayHoursProblem('2027-01-03', '10:00', stay, hours)).toBeNull();
    expect(stayHoursProblem('2027-01-03', '11:00', stay, hours))
      .toBe('Your stay ends at 11:00 on 2027-01-03; please choose an earlier time or another day');
  });

  it('accepts any slot on the days in between', () => {
    expect(stayHoursProblem('2026-12-31', '08:00', stay, hours)).toBeNull();
  });

  it('skips the check without a time slot or without resort hours', () => {
    expect(stayHoursProblem('2026-12-30', undefined, stay, hours)).toBeNull();
    expect(stayHoursProblem('2026-12-30', '09:00', stay, { checkInTime: null, checkOutTime: null })).toBeNull();
  });
});
