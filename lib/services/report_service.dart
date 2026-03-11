import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../utils/currency_helper.dart';
import '../utils/date_helper.dart';

class ReportService {
  static Future<String> exportSalesReportPdf({
    required List<Map<String, dynamic>> orders,
    required String periodLabel,
    required String paymentFilterLabel,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final pdf = pw.Document();

    final totalTransactions = orders.length;
    final totalItems = orders.fold<int>(
      0,
      (sum, order) => sum + ((order['total_item'] as num?)?.toInt() ?? 0),
    );
    final totalOmzet = orders.fold<int>(
      0,
      (sum, order) => sum + ((order['total_amount'] as num?)?.toInt() ?? 0),
    );
    final totalCash = orders
        .where((order) =>
            order['payment_method'].toString().toUpperCase() == 'CASH')
        .fold<int>(
          0,
          (sum, order) => sum + ((order['total_amount'] as num?)?.toInt() ?? 0),
        );
    final totalQris = orders
        .where((order) =>
            order['payment_method'].toString().toUpperCase() == 'QRIS')
        .fold<int>(
          0,
          (sum, order) => sum + ((order['total_amount'] as num?)?.toInt() ?? 0),
        );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFF5F5F5),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Laporan Penjualan ULU Coffee',
                  style: pw.TextStyle(
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Text('Periode: $periodLabel'),
                pw.Text(
                  'Rentang tanggal: ${formatDateRange(startDate, endDate)}',
                ),
                pw.Text('Filter pembayaran: $paymentFilterLabel'),
                pw.Text(
                  'Dibuat pada: ${formatDateTime(DateTime.now().toIso8601String())}',
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Row(
            children: [
              pw.Expanded(
                child: _summaryCard(
                  'Total Transaksi',
                  totalTransactions.toString(),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: _summaryCard(
                  'Total Item',
                  totalItems.toString(),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            children: [
              pw.Expanded(
                child: _summaryCard(
                  'Omzet',
                  formatRupiah(totalOmzet),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: _summaryCard(
                  'Cash / QRIS',
                  '${formatRupiah(totalCash)} / ${formatRupiah(totalQris)}',
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Daftar Transaksi',
            style: pw.TextStyle(
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          if (orders.isEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              child: pw.Text('Tidak ada transaksi pada filter yang dipilih.'),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: const [
                'Invoice',
                'Tanggal',
                'Pembayaran',
                'Item',
                'Total',
                'Dibayar',
                'Kembalian',
              ],
              data: orders.map((order) {
                return [
                  order['invoice_number'].toString(),
                  formatDateTime(order['created_at'].toString()),
                  order['payment_method'].toString(),
                  order['total_item'].toString(),
                  formatRupiah((order['total_amount'] as num).toInt()),
                  formatRupiah((order['amount_paid'] as num).toInt()),
                  formatRupiah((order['change_amount'] as num).toInt()),
                ];
              }).toList(),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF6D4C41),
              ),
              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              cellStyle: const pw.TextStyle(
                fontSize: 8,
              ),
              cellPadding: const pw.EdgeInsets.all(6),
              columnWidths: {
                0: const pw.FlexColumnWidth(2.2),
                1: const pw.FlexColumnWidth(1.8),
                2: const pw.FlexColumnWidth(1.2),
                3: const pw.FlexColumnWidth(0.7),
                4: const pw.FlexColumnWidth(1.3),
                5: const pw.FlexColumnWidth(1.3),
                6: const pw.FlexColumnWidth(1.3),
              },
            ),
        ],
      ),
    );

    final downloadsDir = await getDownloadsDirectory();

    if (downloadsDir == null) {
      throw Exception('Folder Download tidak ditemukan di perangkat ini');
    }

    final safePeriodLabel = periodLabel.toLowerCase().replaceAll(' ', '_');
    final fileName =
        'laporan_${safePeriodLabel}_${formatFileNameDate(DateTime.now())}.pdf';

    final file = File('${downloadsDir.path}/$fileName');

    await file.writeAsBytes(await pdf.save());

    return file.path;
  }

  static pw.Widget _summaryCard(String title, String value) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColor.fromInt(0xFFD7CCC8)),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
