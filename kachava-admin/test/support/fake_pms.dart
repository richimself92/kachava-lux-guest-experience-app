import 'dart:async';

import 'package:kachava_admin_dashboard/domain/booking_origin.dart';
import 'package:kachava_admin_dashboard/domain/list_query.dart';
import 'package:kachava_admin_dashboard/domain/paged_result.dart';
import 'package:kachava_admin_dashboard/domain/pms.dart';

import 'fake_operations.dart';

PmsReservation testPmsReservation(String id,
        {String guest = 'Ana Ruiz',
        String checkIn = '2026-12-01',
        String checkOut = '2026-12-05',
        String? suggestedVillaId,
        String? roomName,
        BookingOrigin? origin,
        int children = 1}) =>
    PmsReservation(
      reservationId: id,
      status: 'confirmed',
      guestName: guest,
      email: 'ana@example.com',
      phone: '+52 998 000 0000',
      adults: 2,
      children: children,
      checkIn: checkIn,
      checkOut: checkOut,
      roomTypeName: 'Ocean Villa',
      sourceName: 'Booking.com',
      inboxStatus: PmsReservation.pending,
      suggestedVillaId: suggestedVillaId,
      roomName: roomName,
      origin: origin,
    );

/// In-memory `/admin/pms`: PENDING [rows], a sync [summary] (or [syncError])
/// and assignments (or [assignError]).
class FakePmsRepository implements PmsRepository {
  final List<PmsReservation> rows = [];
  final List<ListQuery> queries = [];
  final List<(String, String)> assignments = [];
  PmsSyncSummary summary = const PmsSyncSummary();
  Object? syncError;
  Object? assignError;

  /// Cloudbeds rooms (or [roomsError]) of `GET /admin/pms/rooms`.
  final List<PmsRoom> roomList = [];
  Object? roomsError;
  int syncCalls = 0;

  /// When set, [sync] waits for it (to see the progress state).
  Completer<void>? syncGate;

  @override
  Future<PmsSyncSummary> sync() async {
    syncCalls++;
    await syncGate?.future;
    if (syncError != null) throw syncError!;
    return summary;
  }

  @override
  Future<PagedResult<PmsReservation>> pending(ListQuery query) async {
    queries.add(query);
    final q = query.q.toLowerCase();
    final matches =
        rows.where((r) => r.guestName.toLowerCase().contains(q)).toList();
    if (query.sort?.direction == SortDirection.desc) {
      matches.sort((a, b) => b.checkIn.compareTo(a.checkIn));
    } else {
      matches.sort((a, b) => a.checkIn.compareTo(b.checkIn));
    }
    return pageOf(matches, query);
  }

  @override
  Future<String> assign(String reservationId, String villaId) async {
    if (assignError != null) throw assignError!;
    assignments.add((reservationId, villaId));
    rows.removeWhere((r) => r.reservationId == reservationId);
    return 'stay_${assignments.length}';
  }

  @override
  Future<List<PmsRoom>> rooms() async {
    if (roomsError != null) throw roomsError!;
    return List.of(roomList);
  }
}
