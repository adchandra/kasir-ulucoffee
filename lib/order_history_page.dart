import 'package:flutter/material.dart';

import 'database/database_helper.dart';
import 'services/receipt_service.dart';
import 'utils/currency_helper.dart';
import 'utils/date_helper.dart';

class OrderHistoryPage extends StatefulWidget {
  const OrderHistoryPage({super.key});

  @override
  State<OrderHistoryPage> createState() => _OrderHistoryPageState();
}

class _OrderHistoryPageState extends State<OrderHistoryPage> {
  late Future<List<Map<String, dynamic>>> futureOrders;
  String selectedPaymentFilter = 'ALL';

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

  List<Map<String, dynamic>> applyPaymentFilter(
      List<Map<String, dynamic>> orders) {
    if (selectedPaymentFilter == 'ALL') {
      return orders;
    }

    return orders.where((order) {
      final paymentMethod = order['payment_method'].toString().toUpperCase();
      return paymentMethod == selectedPaymentFilter;
    }).toList();
  }

  Future<void> showReceiptPreview(Map<String, dynamic> order) async {
    final orderId = (order['id'] as num).toInt();
    final items = await DatabaseHelper.instance.getOrderItemsByOrderId(orderId);
    final receiptText = await ReceiptService.buildReceiptText(
      order: order,
      items: items,
    );

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Preview Struk'),
          content: SingleChildScrollView(
            child: SelectableText(
              receiptText,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
          ],
        );
      },
    );
  }

  Future<void> openOrderDetail(Map<String, dynamic> order) async {
    final orderId = (order['id'] as num).toInt();
    final items = await DatabaseHelper.instance.getOrderItemsByOrderId(orderId);

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Detail Transaksi'),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Invoice: ${order['invoice_number']}'),
                  const SizedBox(height: 8),
                  Text(
                      'Tanggal: ${formatDateTime(order['created_at'].toString())}'),
                  const SizedBox(height: 8),
                  Text('Kasir: ${order['cashier_name'] ?? '-'}'),
                  const SizedBox(height: 8),
                  Text('Metode bayar: ${order['payment_method']}'),
                  const SizedBox(height: 8),
                  Text(
                    'Uang diterima: ${formatRupiah((order['amount_paid'] as num).toInt())}',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Kembalian: ${formatRupiah((order['change_amount'] as num).toInt())}',
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 8),
                  const Text(
                    'Item Pesanan',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  ...items.map((item) {
                    final qty = (item['qty'] as num).toInt();
                    final price = (item['price'] as num).toInt();
                    final subtotal = (item['subtotal'] as num).toInt();

                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        title: Text(item['menu_name'].toString()),
                        subtitle: Text('$qty x ${formatRupiah(price)}'),
                        trailing: Text(formatRupiah(subtotal)),
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                  const Divider(),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total Item'),
                      Text(
                        order['total_item'].toString(),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total Bayar'),
                      Text(
                        formatRupiah((order['total_amount'] as num).toInt()),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => showReceiptPreview(order),
              child: const Text('Preview Struk'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
          ],
        );
      },
    );
  }

  Widget buildFilterSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: DropdownButtonFormField<String>(
        value: selectedPaymentFilter,
        decoration: const InputDecoration(
          labelText: 'Filter Metode Pembayaran',
          border: OutlineInputBorder(),
        ),
        items: const [
          DropdownMenuItem(value: 'ALL', child: Text('Semua')),
          DropdownMenuItem(value: 'CASH', child: Text('Cash')),
          DropdownMenuItem(value: 'QRIS', child: Text('QRIS')),
        ],
        onChanged: (value) {
          setState(() {
            selectedPaymentFilter = value!;
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Transaksi'),
        actions: [
          IconButton(
            onPressed: refreshOrders,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          buildFilterSection(),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: futureOrders,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                      child: Text('Terjadi error: ${snapshot.error}'));
                }

                final orders = snapshot.data ?? [];
                final filteredOrders = applyPaymentFilter(orders);

                if (filteredOrders.isEmpty) {
                  return const Center(child: Text('Belum ada transaksi'));
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: filteredOrders.length,
                  itemBuilder: (context, index) {
                    final order = filteredOrders[index];

                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        title: Text(order['invoice_number'].toString()),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                                formatDateTime(order['created_at'].toString())),
                            const SizedBox(height: 4),
                            Text('Kasir: ${order['cashier_name'] ?? '-'}'),
                            const SizedBox(height: 4),
                            Text('Metode: ${order['payment_method']}'),
                            const SizedBox(height: 4),
                            Text('Item: ${order['total_item']}'),
                          ],
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatRupiah(
                                  (order['total_amount'] as num).toInt()),
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Lihat Detail',
                              style:
                                  TextStyle(color: Colors.blue, fontSize: 12),
                            ),
                          ],
                        ),
                        onTap: () => openOrderDetail(order),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
