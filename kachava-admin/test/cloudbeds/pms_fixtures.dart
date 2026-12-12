/// Response shapes of the Cloudbeds sync contract
/// (`docs/cloudbeds-sync/PLAN.md`).
library;

const Map<String, dynamic> recordedSyncResult = {
  'fetched': 6,
  'newPending': 3,
  'updated': 2,
  'cancelled': 1,
  'conflicts': 0,
  'dismissed': 1,
  'lastSyncAt': '2026-11-25T15:00:00.000Z',
};

const Map<String, dynamic> recordedPmsReservation = {
  'reservationId': 'CB-1001',
  'provider': 'CLOUDBEDS',
  'status': 'confirmed',
  'guestName': 'Ana Ruiz',
  'email': 'ana@example.com',
  'phone': null,
  'adults': 2,
  'children': 1,
  'checkIn': '2026-12-01',
  'checkOut': '2026-12-05',
  'roomTypeName': 'Ocean Villa',
  'sourceName': 'Booking.com',
  'modifiedAt': '2026-11-24T10:00:00.000Z',
  'syncedAt': '2026-11-25T15:00:00.000Z',
  'stayId': null,
  'inboxStatus': 'PENDING',
};

const Map<String, dynamic> recordedPmsSettings = {
  'autoSync': true,
  'intervalMinutes': 180,
  'lastSyncAt': '2026-11-25T15:00:00.000Z',
  'lastSyncStatus': 'ERROR',
  'lastSyncSummary': {
    'fetched': 6,
    'newPending': 3,
    'updated': 2,
    'cancelled': 1,
    'conflicts': 0,
    'dismissed': 1,
  },
  'lastError': 'Cloudbeds HTTP 500',
  'configured': true,
  'vpoRule': {
    'ratePlanNames': ['VPO Owners'],
    'promoCodes': ['VPO2026', 'OWNER'],
  },
};

const Map<String, dynamic> recordedPmsRoom = {
  'roomId': '668083-0',
  'roomName': 'KAN(1)',
  'roomTypeName': "Villa Ka'an — Heaven",
};
