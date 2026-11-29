import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/booking.dart';

class ReceiptPdfService {
  static final _navy = PdfColor.fromInt(0xFF0B2545);
  static final _gold = PdfColor.fromInt(0xFFB8963E);

  static Future<String> downloadAndShare(BookingRequest b) async {
    final bytes = await buildBookingConfirmationPdf(b);
    final dir = await getTemporaryDirectory();
    final fileName = 'booking-confirmation-${b.reference}.pdf';
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: 'Booking Confirmation - ${b.reference}',
    );
    return file.path;
  }

  static pw.Widget _kv(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 140,
              child: pw.Text(
                k,
                style: pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
              ),
            ),
            pw.Expanded(
              child: pw.Text(
                v,
                style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
              ),
            ),
          ],
        ),
      );

  static pw.Widget _section(String title) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 12, bottom: 4),
        padding: const pw.EdgeInsets.only(bottom: 2),
        decoration: pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _gold, width: 0.8)),
        ),
        child: pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 10.5,
            fontWeight: pw.FontWeight.bold,
            color: _navy,
          ),
        ),
      );

  static Future<Uint8List> buildBookingConfirmationPdf(BookingRequest b) async {
    final doc = pw.Document(
      title: 'Booking Confirmation ${b.reference}',
      author: 'IIT (ISM) Dhanbad - ${b.facilityName}',
    );

    final isConfirmed = b.isConfirmed;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        footer: (ctx) => pw.Text(
          'IIT (ISM) Dhanbad Campus Accommodation. Computer-generated confirmation. Page ${ctx.pageNumber} of ${ctx.pagesCount}.',
          style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600),
        ),
        build: (ctx) => [
          pw.Center(
            child: pw.Column(
              children: [
                pw.Text(
                  'Indian Institute of Technology (Indian School of Mines), Dhanbad',
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: _navy,
                  ),
                ),
                pw.Text(
                  b.facilityName,
                  style: const pw.TextStyle(fontSize: 10.5),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'ACCOMMODATION BOOKING CONFIRMATION & RECEIPT',
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: _gold,
                  ),
                ),
                if (isConfirmed) ...[
                  pw.SizedBox(height: 6),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromInt(0xFFF3EBD3),
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                      border: pw.Border.all(color: _gold, width: 1),
                    ),
                    child: pw.Text(
                      'Your room has been booked.',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          pw.Divider(color: _gold, thickness: 1.4),
          _kv('Booking Reference', b.reference),
          _kv('Facility', b.facilityName),
          _kv('Booking Status', isConfirmed ? 'Confirmed' : b.status.toUpperCase()),
          _kv('Created On', b.createdAt.toLocal().toString().split('.').first),

          _section('Guest & Booker Details'),
          if (b.isBookedForSomeoneElse) ...[
            _kv('Guest Name', b.guestName ?? b.visitorName),
            _kv('Guest Mobile', b.guestPhone ?? '-'),
            _kv('Guest Email', b.guestEmail ?? '-'),
            _kv('Relationship', b.guestRelationship ?? 'Guest'),
            _kv('Booking Reason / Cause', b.bookingCause ?? '-'),
            _kv('Booked by Alumnus', '${b.visitorName} (Alumnus)'),
          ] else ...[
            _kv('Guest / Alumnus', b.visitorName),
            _kv('Mobile', b.mobile),
            _kv('Email', b.email ?? '-'),
            _kv('Purpose of Visit', b.purpose),
          ],
          _kv('Room Type', b.roomType.toUpperCase()),
          _kv('Rooms & Guests', '${b.numRooms} Room(s), ${b.personsLodging} Guest(s)'),
          _kv('Allotted Room No.', b.roomNumber ?? 'To be handed at reception'),
          _kv('Check-in Arrival', b.arrivalAt.toLocal().toString().split('.').first),
          _kv('Check-out Departure', b.departureAt.toLocal().toString().split('.').first),

          _section('Reporting Guidelines & Working Hours'),
          _kv(
            'Reporting Instructions',
            b.reportingInstructions ??
                'Please report at the ${b.facilityName} reception on arrival with government photo ID card.',
          ),
          _kv(
            'Reporting Time',
            b.reportingDateTime ?? b.arrivalAt.toLocal().toString().split('.').first,
          ),
          _kv(
            'Reception Working Hours',
            b.facilityType == 'senior_academic_hostel'
                ? '08:00 AM - 09:00 PM'
                : '09:00 AM - 08:00 PM',
          ),
          _kv(
            'Reception Contact',
            b.facilityType == 'senior_academic_hostel'
                ? '+91-326-2235100 / sah@iitism.ac.in'
                : '+91-326-2235000 / edc@iitism.ac.in',
          ),

          _section('Institutional Guidelines'),
          pw.Text(
            '1. Check-in is granted strictly upon verification of booking reference and government-issued photo ID.\n'
            '2. Campus accommodations adhere strictly to institutional discipline. Consumption of alcohol, tobacco, or contraband is strictly prohibited.\n'
            '3. Category D Alumni tariffs apply as per Executive Development Centre tariff policy.',
            style: const pw.TextStyle(fontSize: 8.5),
          ),
        ],
      ),
    );

    return doc.save();
  }
}
