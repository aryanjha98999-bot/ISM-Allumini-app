import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/booking.dart';

class ReceiptPdfService {
  static final _navy = PdfColor.fromInt(0xFF0B2545);
  static final _gold = PdfColor.fromInt(0xFFC9A24B);
  static final _lightGold = PdfColor.fromInt(0xFFFBF8F0);
  static final _darkGreen = PdfColor.fromInt(0xFF1E6B37);
  static final _lineGrey = PdfColor.fromInt(0xFFD6D6D6);

  static Future<String> downloadAndShare(BookingRequest b) async {
    final bytes = await buildBookingConfirmationPdf(b);
    final dir = await getTemporaryDirectory();
    final fileName = 'booking-confirmation-${b.reference}.pdf';
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: 'IIT (ISM) Dhanbad - Booking Requisition & Confirmation ${b.reference}',
    );
    return file.path;
  }

  static pw.Widget _tableRow(String label, String value) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _lineGrey, width: 0.5),
        ),
      ),
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 170,
            child: pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value.isEmpty ? '—' : value,
              style: const pw.TextStyle(
                fontSize: 8.5,
                color: PdfColors.black,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _sectionHeader(String title) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8, bottom: 2),
      padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 6),
      decoration: pw.BoxDecoration(
        color: _lightGold,
        border: pw.Border.all(color: _gold, width: 0.8),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
      ),
      child: pw.Text(
        title.toUpperCase(),
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: pw.FontWeight.bold,
          color: _navy,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  static pw.Widget _approvalStamp({
    required String role,
    required String authority,
    required String status,
    required bool isApproved,
    required String timestamp,
  }) {
    final borderColor = isApproved ? _darkGreen : PdfColors.grey500;
    final textColor = isApproved ? _darkGreen : PdfColors.grey700;

    return pw.Container(
      width: 155,
      padding: const pw.EdgeInsets.all(6),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: borderColor, width: 1.2),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
        color: isApproved ? PdfColor.fromInt(0xFFF2F9F4) : PdfColor.fromInt(0xFFF9F9F9),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Text(
            isApproved ? '[DIGITALLY APPROVED]' : 'PENDING APPROVAL',
            style: pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: textColor,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            role,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: _navy,
            ),
          ),
          pw.Text(
            authority,
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(
              fontSize: 7,
              color: PdfColors.grey700,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            timestamp,
            style: const pw.TextStyle(
              fontSize: 6.5,
              color: PdfColors.grey600,
            ),
          ),
        ],
      ),
    );
  }

  static Future<Uint8List> buildBookingConfirmationPdf(BookingRequest b) async {
    final doc = pw.Document(
      title: 'IIT (ISM) Dhanbad - ${b.facilityName} Requisition ${b.reference}',
      author: 'IIT (ISM) Dhanbad Centenary Alumni Association',
    );

    final isSah = b.isSah;
    final isSuite = b.roomType.toLowerCase() == 'suite';
    final isConfirmed = b.isConfirmed;
    final dateStr = b.createdAt.toLocal().toString().split('.').first;
    final arrivalStr = b.arrivalAt.toLocal().toString().split('.').first;
    final departureStr = b.departureAt.toLocal().toString().split('.').first;

    // PAGE 1: REQUISITION & ALLOTMENT FORM
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // Header
            pw.Center(
              child: pw.Column(
                children: [
                  pw.Text(
                    'Indian Institute of Technology (Indian School of Mines), Dhanbad',
                    style: pw.TextStyle(
                      fontSize: 12.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    isSah
                        ? 'SENIOR ACADEMIC HOSTEL (SAH) - REQUISITION & ALLOTMENT'
                        : 'EXECUTIVE DEVELOPMENT CENTRE (EDC) - REQUISITION & ALLOTMENT',
                    style: pw.TextStyle(
                      fontSize: 9.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _gold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  pw.Text(
                    'CATEGORY C: ALUMNI TARIFF SCHEDULE (1926-2026 CENTENARY)',
                    style: const pw.TextStyle(
                      fontSize: 7.5,
                      color: PdfColors.grey700,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: pw.BoxDecoration(
                color: _navy,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'REFERENCE ID: ${b.reference}',
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                  ),
                  pw.Text(
                    'STATUS: ${b.status.toUpperCase()}',
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: _gold,
                    ),
                  ),
                  pw.Text(
                    'DATE: $dateStr',
                    style: const pw.TextStyle(
                      fontSize: 8,
                      color: PdfColors.white,
                    ),
                  ),
                ],
              ),
            ),

            if (isConfirmed) ...[
              pw.SizedBox(height: 6),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 10),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFFE8F5E9),
                  border: pw.Border.all(color: _darkGreen, width: 1.2),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Center(
                  child: pw.Text(
                    'YOUR ROOM HAS BEEN BOOKED & CONFIRMED',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: _darkGreen,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ],

            pw.SizedBox(height: 6),

            // SECTION 1: VISITOR & BOOKING DETAILS
            _sectionHeader('Section 1: Visitor & Booking Details'),
            _tableRow('Campus Accommodation', b.facilityName),
            _tableRow(
              'Booked For',
              b.isBookedForSomeoneElse
                  ? 'Guest: ${b.guestName ?? "Guest"} (Relation: ${b.guestRelationship ?? "Family/Guest"})'
                  : 'Self (Alumnus)',
            ),
            _tableRow('Primary Visitor Name', b.visitorName),
            _tableRow('Contact Mobile & Email', '${b.mobile}  |  ${b.email ?? "—"}'),
            _tableRow('Purpose of Visit', b.bookingCause ?? b.purpose),
            _tableRow(
              'Room Configuration',
              '${b.numRooms} Room(s) · ${b.roomType.toUpperCase()} · ${b.personsLodging} Guest(s)',
            ),
            _tableRow('Scheduled Check-in (Arrival)', arrivalStr),
            _tableRow('Scheduled Check-out (Departure)', departureStr),
            if (b.isBookedForSomeoneElse && b.guestIdNumber != null)
              _tableRow(
                'Guest Photo ID Proof',
                '${(b.guestIdType ?? "ID").toUpperCase()}: ${b.guestIdNumber}',
              ),

            // SECTION 2: BILL SETTLED BY
            _sectionHeader('Section 2: Bill Settled By'),
            _tableRow(
              'Lodging Bill Settlement',
              'Settled by Alumnus Visitor / Guest upon Checkout',
            ),
            _tableRow('Food & Mess Charges', 'Payable directly at dining hall / restaurant'),
            if (isSah) _tableRow('Project No. (if applicable)', 'Alumni Centenary Privileged'),

            // SECTION 3: INDENTER DETAILS
            _sectionHeader('Section 3: Indenter Details (IIT ISM Alumnus)'),
            _tableRow('Indenter Name', '${b.visitorName} (Centenary Alumnus)'),
            _tableRow('Indenter Contact', '${b.mobile}  |  ${b.email ?? "—"}'),
            _tableRow(
              'Indenter Undertaking',
              'Alumnus accepts institutional responsibility for guest discipline and dues.',
            ),

            // SECTION 4: OFFICE ALLOTMENT
            _sectionHeader('Section 4: For Office Use Only (Allotment)'),
            _tableRow(
              'Room Allotment',
              b.roomNumber != null && b.roomNumber!.isNotEmpty
                  ? 'Allotted Room No.: ${b.roomNumber}'
                  : (isConfirmed ? 'Room confirmed (Key issued at reception)' : 'To be assigned upon desk check-in'),
            ),
            _tableRow(
              'Allotment Authority',
              isSah ? 'Senior Academic Hostel Reception Desk' : 'EDC Guest House Caretaker Desk',
            ),

            // SECTION 5: APPROVAL WORKFLOW
            _sectionHeader('Section 5: Approval Authority Workflow'),
            pw.SizedBox(height: 4),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: isSah
                  ? [
                      _approvalStamp(
                        role: 'Professor-in-Charge',
                        authority: 'Senior Academic Hostel',
                        status: 'Approved',
                        isApproved: true,
                        timestamp: dateStr,
                      ),
                      _approvalStamp(
                        role: 'Dean (CEP)',
                        authority: 'Continuing Education Programme',
                        status: isConfirmed ? 'Approved' : 'Pending',
                        isApproved: isConfirmed,
                        timestamp: isConfirmed ? dateStr : 'In Review',
                      ),
                      if (isSuite)
                        _approvalStamp(
                          role: 'Director / Dy Director',
                          authority: 'IIT (ISM) Dhanbad',
                          status: isConfirmed ? 'Approved' : 'Pending',
                          isApproved: isConfirmed,
                          timestamp: isConfirmed ? dateStr : 'In Review',
                        ),
                    ]
                  : [
                      _approvalStamp(
                        role: 'Office In-Charge',
                        authority: 'Executive Development Centre',
                        status: 'Approved',
                        isApproved: true,
                        timestamp: dateStr,
                      ),
                      _approvalStamp(
                        role: 'Dean (Admin) / Assoc Dean',
                        authority: 'Institute Administration',
                        status: isConfirmed ? 'Approved' : 'Pending',
                        isApproved: isConfirmed,
                        timestamp: isConfirmed ? dateStr : 'In Review',
                      ),
                      if (isSuite)
                        _approvalStamp(
                          role: 'Director / Dy Director',
                          authority: 'IIT (ISM) Dhanbad',
                          status: isConfirmed ? 'Approved' : 'Pending',
                          isApproved: isConfirmed,
                          timestamp: isConfirmed ? dateStr : 'In Review',
                        ),
                    ],
            ),
            pw.Spacer(),
            pw.Text(
              'Page 1 of 2 · Requisition & Allotment · IIT (ISM) Dhanbad Computer-Generated Document',
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
            ),
          ],
        ),
      ),
    );

    // PAGE 2: GENERAL RULES & CONDITIONS
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Center(
              child: pw.Column(
                children: [
                  pw.Text(
                    'Indian Institute of Technology (Indian School of Mines), Dhanbad',
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _navy),
                  ),
                  pw.Text(
                    'GENERAL RULES AND GUIDELINES FOR CAMPUS ACCOMMODATION',
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _navy),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    isSah
                        ? 'Senior Academic Hostel (SAH) Institutional Regulations'
                        : 'Executive Development Centre (EDC) Institutional Regulations',
                    style: pw.TextStyle(fontSize: 8.5, color: _gold, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Divider(color: _gold, thickness: 1),
            pw.SizedBox(height: 8),

            pw.Text(
              '1. TIMING & CHECK-IN / CHECK-OUT POLICY',
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _navy),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 8, top: 3, bottom: 8),
              child: pw.Text(
                isSah
                    ? '- Standard check-in time is 12:00 PM and check-out time is 10:00 AM.\n'
                      '- Accommodation is booked on a 24-hour cycle or fixed-slot basis. Extension of stay is subject to room availability and prior written approval.\n'
                      '- Advance requisition notice of at least 24 working hours is required for all SAH requisitions.'
                    : '- EDC follows a 24-hour cycle check-in/check-out from the recorded arrival time.\n'
                      '- Check-in can be requested at any hour subject to advance notice of at least 24 hours.\n'
                      '- Overstay beyond the booked period without approval will incur standard non-concessional charges.',
                style: const pw.TextStyle(fontSize: 8, height: 1.35),
              ),
            ),

            pw.Text(
              '2. PHOTO IDENTITY VERIFICATION MANDATORY',
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _navy),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 8, top: 3, bottom: 8),
              child: pw.Text(
                '- All guests and alumni must present a valid government-issued photo identity proof at the time of check-in (Aadhaar Card, Passport, Driving Licence, Voter ID, or PAN Card).\n'
                '- Foreign nationals must produce a valid Passport and Indian Visa / OCI card alongside registration Form-C as required by law.',
                style: const pw.TextStyle(fontSize: 8, height: 1.35),
              ),
            ),

            pw.Text(
              '3. DISCIPLINE & CAMPUS PROHIBITIONS',
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _navy),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 8, top: 3, bottom: 8),
              child: pw.Text(
                '- IIT (ISM) Dhanbad is a strictly regulated educational campus. Consumption of alcohol, tobacco/smoking, narcotics, and gambling on premises is strictly prohibited.\n'
                '- Any breach of campus discipline will result in immediate cancellation of booking, forfeiture of dues, and reporting to competent authorities.',
                style: const pw.TextStyle(fontSize: 8, height: 1.35),
              ),
            ),

            pw.Text(
              '4. CANCELLATION & AMENDMENT POLICY',
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _navy),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 8, top: 3, bottom: 8),
              child: pw.Text(
                '- Written notice of cancellation must be submitted at least 24 hours prior to the scheduled arrival time.\n'
                '- Cancellations made with less than 24 hours notice or no-shows may incur retention charges equivalent to one day tariff.',
                style: const pw.TextStyle(fontSize: 8, height: 1.35),
              ),
            ),

            pw.Text(
              '5. FINANCIAL LIABILITY & BILL SETTLEMENT',
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _navy),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 8, top: 3, bottom: 8),
              child: pw.Text(
                '- The Alumnus Indenter shall be personally responsible for all financial dues and damages to institute property caused by the visitor during their stay if not cleared at checkout.\n'
                '- Category C Alumni tariffs apply for standard alumni visits (Standard: Rs. 1,000/day, Suite: Rs. 1,500/day + 12% GST).',
                style: const pw.TextStyle(fontSize: 8, height: 1.35),
              ),
            ),

            pw.Spacer(),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: _lineGrey, width: 0.8),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                color: _lightGold,
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'EDC Reception: +91-326-2235000 | edc@iitism.ac.in',
                        style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.black),
                      ),
                      pw.Text(
                        'SAH Reception: +91-326-2235100 | sah@iitism.ac.in',
                        style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.black),
                      ),
                    ],
                  ),
                  pw.Text(
                    'IIT (ISM) Dhanbad · Centenary Year 2026',
                    style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: _navy),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              'Page 2 of 2 · Rules & Institutional Guidelines · IIT (ISM) Dhanbad',
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }
}
