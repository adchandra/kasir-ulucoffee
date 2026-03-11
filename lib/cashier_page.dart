import 'package:flutter/material.dart';
import 'database/database_helper.dart';
import 'menu_page.dart';
import 'utils/currency_helper.dart';
import 'order_history_page.dart';
import 'report_page.dart';

class CartItem {
  final int menuId;
  final String name;
  final String categoryName;
  final int price;
  int qty;

  CartItem({
    required this.menuId,
    required this.name,
    required this.categoryName,
    required this.price,
    this.qty = 1,
  });

  int get subtotal => price * qty;
}

class CashierPage extends StatefulWidget {
  const CashierPage({super.key});

  @override
  State<CashierPage> createState() => _CashierPageState();
}

class _CashierPageState extends State<CashierPage> {
  late Future<List<Map<String, dynamic>>> futureMenus;
  final List<CartItem> cart = [];

  @override
  void initState() {
    super.initState();
    loadMenus();
  }

  void loadMenus() {
    futureMenus = DatabaseHelper.instance.getActiveMenus();
  }

  void refreshMenus() {
    setState(() {
      loadMenus();
    });
  }

  void addToCart(Map<String, dynamic> menu) {
    final menuId = (menu['id'] as num).toInt();
    final index = cart.indexWhere((item) => item.menuId == menuId);

    setState(() {
      if (index != -1) {
        cart[index].qty += 1;
      } else {
        cart.add(
          CartItem(
            menuId: menuId,
            name: menu['name'].toString(),
            categoryName: menu['category_name'].toString(),
            price: (menu['price'] as num).toInt(),
          ),
        );
      }
    });
  }

  void increaseQty(CartItem item) {
    setState(() {
      item.qty += 1;
    });
  }

  void decreaseQty(CartItem item) {
    setState(() {
      if (item.qty > 1) {
        item.qty -= 1;
      } else {
        cart.remove(item);
      }
    });
  }

  void removeItem(CartItem item) {
    setState(() {
      cart.remove(item);
    });
  }

  int get totalItems {
    return cart.fold(0, (sum, item) => sum + item.qty);
  }

  int get totalAmount {
    return cart.fold(0, (sum, item) => sum + item.subtotal);
  }

  String twoDigits(int value) {
    return value.toString().padLeft(2, '0');
  }

  String generateInvoiceNumber() {
    final now = DateTime.now();
    return 'ULU${now.year}${twoDigits(now.month)}${twoDigits(now.day)}-${twoDigits(now.hour)}${twoDigits(now.minute)}${twoDigits(now.second)}';
  }

  Future<void> openMenuManagement() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const MenuPage(),
      ),
    );

    refreshMenus();
  }

  Future<void> openOrderHistory() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const OrderHistoryPage(),
      ),
    );
  }

  Future<void> completeCheckout({
    required String paymentMethod,
    required int amountPaid,
    required int changeAmount,
  }) async {
    final invoiceNumber = generateInvoiceNumber();

    final items = cart.map((item) {
      return {
        'menu_id': item.menuId,
        'menu_name': item.name,
        'price': item.price,
        'qty': item.qty,
        'subtotal': item.subtotal,
      };
    }).toList();

    await DatabaseHelper.instance.createOrder(
      invoiceNumber: invoiceNumber,
      totalAmount: totalAmount,
      totalItem: totalItems,
      paymentMethod: paymentMethod,
      amountPaid: amountPaid,
      changeAmount: changeAmount,
      items: items,
    );

    if (!mounted) return;

    final totalBayar = totalAmount;
    final jumlahItem = totalItems;

    setState(() {
      cart.clear();
    });

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Checkout Berhasil'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Invoice: $invoiceNumber'),
              const SizedBox(height: 8),
              Text('Metode bayar: $paymentMethod'),
              const SizedBox(height: 8),
              Text('Jumlah item: $jumlahItem'),
              const SizedBox(height: 8),
              Text('Total bayar: ${formatRupiah(totalBayar)}'),
              const SizedBox(height: 8),
              Text('Uang diterima: ${formatRupiah(amountPaid)}'),
              const SizedBox(height: 8),
              Text('Kembalian: ${formatRupiah(changeAmount)}'),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  Future<void> showPaymentDialog() async {
    if (cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Keranjang masih kosong'),
        ),
      );
      return;
    }

    String paymentMethod = 'CASH';
    final TextEditingController amountPaidController = TextEditingController();

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            final int amountPaid = paymentMethod == 'QRIS'
                ? totalAmount
                : int.tryParse(amountPaidController.text) ?? 0;

            final int changeAmount = amountPaid - totalAmount;
            final bool isCash = paymentMethod == 'CASH';

            return AlertDialog(
              title: const Text('Pembayaran'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total bayar: ${formatRupiah(totalAmount)}'),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: paymentMethod,
                      decoration: const InputDecoration(
                        labelText: 'Metode Pembayaran',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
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
                        setStateDialog(() {
                          paymentMethod = value!;
                          if (paymentMethod == 'QRIS') {
                            amountPaidController.text = totalAmount.toString();
                          } else {
                            amountPaidController.clear();
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: amountPaidController,
                      keyboardType: TextInputType.number,
                      enabled: isCash,
                      decoration: InputDecoration(
                        labelText:
                            isCash ? 'Uang Pembeli' : 'Nominal Pembayaran QRIS',
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) {
                        setStateDialog(() {});
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Kembalian: ${formatRupiah(changeAmount < 0 ? 0 : changeAmount)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (isCash &&
                        amountPaidController.text.isNotEmpty &&
                        changeAmount < 0)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Uang pembeli kurang',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    if (paymentMethod == 'QRIS')
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Pembayaran QRIS diproses di luar aplikasi. Di aplikasi ini hanya dicatat sebagai lunas sesuai total transaksi.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final int finalAmountPaid = paymentMethod == 'QRIS'
                        ? totalAmount
                        : int.tryParse(amountPaidController.text) ?? 0;

                    final int finalChange = finalAmountPaid - totalAmount;

                    if (paymentMethod == 'CASH') {
                      if (amountPaidController.text.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Uang pembeli wajib diisi'),
                          ),
                        );
                        return;
                      }

                      if (finalAmountPaid < totalAmount) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Uang pembeli kurang'),
                          ),
                        );
                        return;
                      }
                    }

                    Navigator.pop(dialogContext);

                    await completeCheckout(
                      paymentMethod: paymentMethod,
                      amountPaid: finalAmountPaid,
                      changeAmount: finalChange < 0 ? 0 : finalChange,
                    );
                  },
                  child: const Text('Proses Checkout'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> openReportPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ReportPage(),
      ),
    );
  }

  Widget buildMenuGrid(List<Map<String, dynamic>> menus, bool isTablet) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: menus.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isTablet ? 3 : 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: isTablet ? 1.35 : 1.15,
      ),
      itemBuilder: (context, index) {
        final item = menus[index];

        return InkWell(
          onTap: () => addToCart(item),
          child: Card(
            elevation: 3,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['name'].toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item['category_name'].toString(),
                    style: const TextStyle(
                      color: Colors.grey,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    formatRupiah((item['price'] as num).toInt()),
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.green,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => addToCart(item),
                      child: const Text('Tambah'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget buildCartPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.brown.shade50,
        border: Border(
          left: BorderSide(
            color: Colors.brown.shade200,
          ),
        ),
      ),
      child: Column(
        children: [
          const Text(
            'Keranjang',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: cart.isEmpty
                ? const Center(
                    child: Text('Belum ada pesanan'),
                  )
                : ListView.builder(
                    itemCount: cart.length,
                    itemBuilder: (context, index) {
                      final item = cart[index];

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(item.categoryName),
                              const SizedBox(height: 6),
                              Text(formatRupiah(item.price)),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  IconButton(
                                    onPressed: () => decreaseQty(item),
                                    icon:
                                        const Icon(Icons.remove_circle_outline),
                                  ),
                                  Text(
                                    item.qty.toString(),
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                  IconButton(
                                    onPressed: () => increaseQty(item),
                                    icon: const Icon(Icons.add_circle_outline),
                                  ),
                                  const Spacer(),
                                  Text(
                                    formatRupiah(item.subtotal),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () => removeItem(item),
                                    icon: const Icon(
                                      Icons.delete,
                                      color: Colors.red,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          const Divider(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Total Item'),
              Text(
                totalItems.toString(),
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
                formatRupiah(totalAmount),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: showPaymentDialog,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text('Checkout'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= 900;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Kasir ULU Coffe'),
            actions: [
              IconButton(
                onPressed: openReportPage,
                icon: const Icon(Icons.assessment),
              ),
              IconButton(
                onPressed: openOrderHistory,
                icon: const Icon(Icons.receipt_long),
              ),
              IconButton(
                onPressed: refreshMenus,
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                onPressed: openMenuManagement,
                icon: const Icon(Icons.menu_book),
              ),
            ],
          ),
          body: FutureBuilder<List<Map<String, dynamic>>>(
            future: futureMenus,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Text('Terjadi error: ${snapshot.error}'),
                );
              }

              final menus = snapshot.data ?? [];

              if (menus.isEmpty) {
                return const Center(
                  child: Text('Belum ada menu aktif'),
                );
              }

              if (isTablet) {
                return Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: buildMenuGrid(menus, true),
                    ),
                    SizedBox(
                      width: 360,
                      child: buildCartPanel(),
                    ),
                  ],
                );
              }

              return Column(
                children: [
                  Expanded(
                    child: buildMenuGrid(menus, false),
                  ),
                  SizedBox(
                    height: 320,
                    child: buildCartPanel(),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
