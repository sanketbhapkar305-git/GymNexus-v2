// PDF receipts (package:pdf) shared via share_plus.
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/models.dart';
import '../data/repository.dart';
import '../logic/calc.dart';
import '../ui/format.dart';
import 'share_export.dart';

class ReceiptService {
  static Future<File> build(AppState app, Payment pay) async {
    final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/IBMPlexSans-Regular.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/IBMPlexSans-Bold.ttf'));
    final member = app.memberById(pay.memberId);
    final loc = app.locationById(pay.locationId);
    final sub = pay.subscriptionId == null ? null : app.subs.where((s) => s.id == pay.subscriptionId).firstOrNull;
    final prof = app.profile ?? BusinessProfile();
    pw.ImageProvider? logo;
    try {
      if (prof.logoPath != null && File(prof.logoPath!).existsSync()) {
        logo = pw.MemoryImage(await File(prof.logoPath!).readAsBytes());
      } else {
        final b = await rootBundle.load('assets/images/gymnexus_icon.png');
        logo = pw.MemoryImage(b.buffer.asUint8List());
      }
    } catch (_) {}
    final cur = prof.currency;
    String m(num v) => '$cur${formatIndianNumber(v)}';
    final paid = sub == null ? pay.amount : app.paidFor(sub.id!);
    final balance = sub == null ? 0 : balanceOf(sub.lite, paid);

    final doc = pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold));
    final navy = PdfColor.fromInt(0xFF111827);
    final primary = PdfColor.fromInt(0xFF6C5DD3);
    pw.Widget row(String k, String v, {bool b = false}) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 4),
          child: pw.Row(children: [
            pw.Expanded(child: pw.Text(k, style: const pw.TextStyle(color: PdfColors.grey700))),
            pw.Text(v, style: pw.TextStyle(fontWeight: b ? pw.FontWeight.bold : pw.FontWeight.normal)),
          ]),
        );
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(28),
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Container(
          padding: const pw.EdgeInsets.all(14),
          decoration: pw.BoxDecoration(color: navy, borderRadius: pw.BorderRadius.circular(12)),
          child: pw.Row(children: [
            if (logo != null)
              pw.ClipRRect(
                  horizontalRadius: 8,
                  verticalRadius: 8,
                  child: pw.Image(logo, width: 40, height: 40, fit: pw.BoxFit.cover)),
            pw.SizedBox(width: 10),
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                pw.Text(prof.name, style: pw.TextStyle(color: PdfColors.white, fontSize: 16, fontWeight: pw.FontWeight.bold)),
                pw.Text([loc?.name, loc?.address].where((e) => e != null && e.isNotEmpty).join(' · '),
                    style: const pw.TextStyle(color: PdfColors.grey300, fontSize: 9)),
                if ((loc?.phone ?? prof.phone).isNotEmpty)
                  pw.Text(loc?.phone.isNotEmpty == true ? loc!.phone : prof.phone,
                      style: const pw.TextStyle(color: PdfColors.grey300, fontSize: 9)),
              ]),
            ),
            pw.Text('RECEIPT', style: pw.TextStyle(color: PdfColor.fromInt(0xFF38BDF8), fontWeight: pw.FontWeight.bold)),
          ]),
        ),
        pw.SizedBox(height: 16),
        row('Receipt no.', pay.receiptNo, b: true),
        row('Date', fmtDay(pay.date)),
        row('Member', '${member?.name ?? ''} (${member?.memberCode ?? ''})'),
        if (member != null) row('Phone', member.phone),
        if (sub != null) row('Plan', '${sub.planName} · ${fmtDay(sub.startDate)} → ${fmtDay(sub.endDate)}'),
        row('Payment mode', pay.mode),
        if (pay.note.isNotEmpty) row('Note', pay.note),
        pw.Divider(color: PdfColors.grey300),
        if (sub != null) ...[
          row('Plan amount', m(sub.amount)),
          if (sub.discount > 0) row('Discount', '- ${m(sub.discount)}'),
          if (sub.admissionFee > 0) row('Admission fee', m(sub.admissionFee)),
        ],
        pw.Container(
          margin: const pw.EdgeInsets.symmetric(vertical: 8),
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFDDD7FA), borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Row(children: [
            pw.Expanded(child: pw.Text('Amount received', style: pw.TextStyle(color: primary, fontWeight: pw.FontWeight.bold))),
            pw.Text(m(pay.amount), style: pw.TextStyle(fontSize: 16, color: primary, fontWeight: pw.FontWeight.bold)),
          ]),
        ),
        if (sub != null) row('Balance due', m(balance), b: balance > 0),
        pw.Spacer(),
        pw.Center(
            child: pw.Text('Thank you for training with ${prof.name}!', style: const pw.TextStyle(fontSize: 10))),
        pw.SizedBox(height: 4),
        pw.Center(
            child: pw.Text('Powered by GymNexus', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600))),
      ]),
    ));
    final bytes = await doc.save();
    return Exporter.writeTemp('Receipt-${pay.receiptNo}.pdf', bytes);
  }

  static Future<void> share(AppState app, Payment pay) async {
    final f = await build(app, pay);
    await Exporter.shareFile(f, mime: 'application/pdf', text: 'Receipt ${pay.receiptNo}');
  }
}
