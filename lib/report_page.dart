import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';

import 'database/database_helper.dart';
import 'services/report_service.dart';
import 'utils/currency_helper.dart';
import 'utils/date_helper.dart';

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  late Future<List<Map<String, dynamic>>> futureOrders;

  String selectedPeriod = 'DAILY';
  String selectedPayment = 'ALL';

  @override
  void initState() {
    super.initState();
    loadOrders();
  }

  void loadOrders() {
    futureOrders = DatabaseHelper.instance.getAllOrders();
  }

  void refreshOrders() {
    setState(() {
      loadOrders();
    });
  }

  DateTime get startDate {
    final now = DateTime.now();

    if (selectedPeriod == 'DAILY') {
      return DateTime(now.year, now.month, now.day);
    }

    if (selectedPeriod == 'WEEKLY') {
      final today = DateTime(now.year, now.month, now.day);
      return today.subtract(Duration(days: today.weekday - 1));
    }

    return DateTime(now.year, now.month, 1);
  }

  DateTime get endDateExclusive {
    if (selectedPeriod == 'DAILY') {
      return startDate.add(const Duration(days: 1));
    }

    if (selectedPeriod == 'WEEKLY') {
      return startDate.add(const Duration(days: 7));
    }

    return DateTime(startDate.year, startDate.month + 1, 1);
  }

  String get periodLabel {
    switch (selectedPeriod) {
      case 'DAILY':
        return 'Harian';
      case 'WEEKLY':
        return 'Mingguan';
      case 'MONTHLY':
        return 'Bulanan';
      default:
        return 'Harian';
    }
  }

  String get paymentLabel {
    switch (selectedPayment) {
      case 'ALL':
        return 'Semua';
      case 'CASH':
        return 'Cash';
      case 'QRIS':
        return 'QRIS';
      default:
        return 'Semua';
    }
  }

  List<Map<String, dynamic>> applyFilters(List<Map<String, dynamic>> orders) {
    return orders.where((order) {
      final createdAt =
          DateTime.parse(order['created_at'].toString()).toLocal();
      final paymentMethod = order['payment_method'].toString().toUpperCase();

      final inRange = !createdAt.isBefore(startDate) &&
          createdAt.isBefore(endDateExclusive);

      final paymentMatch =
          selectedPayment == 'ALL' || paymentMethod == selectedPayment;

      return inRange && paymentMatch;
    }).toList();
  }

  int sumField(List<Map<String, dynamic>> data, String field) {
    return data.fold<int>(
      0,
      (sum, item) => sum + ((item[field] as num?)?.toInt() ?? 0),
    );
  }

  Future<void> exportPdf(List<Map<String, dynamic>> filteredOrders) async {
    final filePath = await ReportService.exportSalesReportPdf(
      orders: filteredOrders,
      periodLabel: periodLabel,
      paymentFilterLabel: paymentLabel,
      startDate: startDate,
      endDate: endDateExclusive,
    );

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('PDF Berhasil Disimpan'),
          content: Text(
            'File berhasil disimpan di:\n\n$filePath',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await OpenFilex.open(filePath);
              },
              child: const Text('Buka PDF'),
            ),
          ],
        );
      },
    );
  }

  Widget buildSummaryCard(String title, String value) {
    return Container(
      width: 220,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.brown.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.brown.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildFilters() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          DropdownButtonFormField<String>(
            value: selectedPeriod,
            decoration: const InputDecoration(
              labelText: 'Periode Laporan',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'DAILY',
                child: Text('Harian'),
              ),
              DropdownMenuItem(
                value: 'WEEKLY',
                child: Text('Mingguan'),
              ),
              DropdownMenuItem(
                value: 'MONTHLY',
                child: Text('Bulanan'),
              ),
            ],
            onChanged: (value) {
              setState(() {
                selectedPeriod = value!;
              });
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: selectedPayment,
            decoration: const InputDecoration(
              labelText: 'Metode Pembayaran',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'ALL',
                child: Text('Semua'),
              ),
              DropdownMenuItem(
                value: 'CASH',
                child: Text('Cash'),
              ),
              DropdownMenuItem(
                value: 'QRIS',
                child: Text('QRIS'),
              ),
            ],
            onChanged: (value) {
              setState(() {
                selectedPayment = value!;
              });
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Penjualan'),
        actions: [
          IconButton(
            onPressed: refreshOrders,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          buildFilters(),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: futureOrders,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text('Terjadi error: ${snapshot.error}'),
                  );
                }

                final allOrders = snapshot.data ?? [];
                final filteredOrders = applyFilters(allOrders);

                final totalTransactions = filteredOrders.length;
                final totalItems = sumField(filteredOrders, 'total_item');
                final totalOmzet = sumField(filteredOrders, 'total_amount');
                final totalCash = filteredOrders
                    .where((e) =>
                        e['payment_method'].toString().toUpperCase() == 'CASH')
                    .fold<int>(
                      0,
                      (sum, item) =>
                          sum + ((item['total_amount'] as num?)?.toInt() ?? 0),
                    );
                final totalQris = filteredOrders
                    .where((e) =>
                        e['payment_method'].toString().toUpperCase() == 'QRIS')
                    .fold<int>(
                      0,
                      (sum, item) =>
                          sum + ((item['total_amount'] as num?)?.toInt() ?? 0),
                    );

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Rentang: ${formatDateRange(startDate, endDateExclusive)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: () => exportPdf(filteredOrders),
                            icon: const Icon(Icons.picture_as_pdf),
                            label: const Text('Export PDF'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          buildSummaryCard(
                            'Total Transaksi',
                            totalTransactions.toString(),
                          ),
                          const SizedBox(width: 12),
                          buildSummaryCard(
                            'Total Item',
                            totalItems.toString(),
                          ),
                          const SizedBox(width: 12),
                          buildSummaryCard(
                            'Omzet',
                            formatRupiah(totalOmzet),
                          ),
                          const SizedBox(width: 12),
                          buildSummaryCard(
                            'Cash',
                            formatRupiah(totalCash),
                          ),
                          const SizedBox(width: 12),
                          buildSummaryCard(
                            'QRIS',
                            formatRupiah(totalQris),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: filteredOrders.isEmpty
                          ? const Center(
                              child:
                                  Text('Tidak ada transaksi pada filter ini'),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: filteredOrders.length,
                              itemBuilder: (context, index) {
                                final order = filteredOrders[index];

                                return Card(
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    title: Text(
                                      order['invoice_number'].toString(),
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const SizedBox(height: 4),
                                        Text(
                                          formatDateTime(
                                            order['created_at'].toString(),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Metode: ${order['payment_method']}',
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Item: ${order['total_item']}',
                                        ),
                                      ],
                                    ),
                                    trailing: Text(
                                      formatRupiah(
                                        (order['total_amount'] as num).toInt(),
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
