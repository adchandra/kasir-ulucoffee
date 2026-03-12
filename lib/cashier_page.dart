import 'package:flutter/material.dart';

import 'database/database_helper.dart';
import 'menu_page.dart';
import 'order_history_page.dart';
import 'printer_page.dart';
import 'report_page.dart';
import 'services/printer_service.dart';
import 'services/receipt_service.dart';
import 'settings_page.dart';
import 'users_page.dart';
import 'utils/currency_helper.dart';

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

class _CheckoutDialogAction {
  final bool openPreview;
  final bool printBluetooth;

  const _CheckoutDialogAction({
    this.openPreview = false,
    this.printBluetooth = false,
  });
}

class CashierPage extends StatefulWidget {
  const CashierPage({super.key});

  @override
  State<CashierPage> createState() => _CashierPageState();
}

class _CashierPageState extends State<CashierPage> {
  late Future<List<Map<String, dynamic>>> futureMenus;
  final List<CartItem> cart = [];

  String storeName = 'ULU COFFE';
  String activeUserName = 'User';
  String activeUserRole = 'cashier';

  bool _isPaymentDialogOpen = false;
  bool _isCheckoutProcessing = false;
  bool _isSuccessDialogOpen = false;
  bool _isBluetoothPrintProcessing = false;

  bool get isAdmin => activeUserRole == 'admin';

  @override
  void initState() {
    super.initState();
    loadMenus();
    loadAppInfo();
  }

  void loadMenus() {
    futureMenus = DatabaseHelper.instance.getActiveMenus();
  }

  Future<void> loadAppInfo() async {
    final settings = await DatabaseHelper.instance.getAppSettings();

    if (!mounted) return;

    setState(() {
      storeName = settings['store_name'].toString();

      final sessionUserName =
          settings['active_user_name']?.toString().trim() ?? '';
      final sessionUserRole =
          settings['active_user_role']?.toString().trim() ?? '';

      activeUserName = sessionUserName.isEmpty ? 'User' : sessionUserName;
      activeUserRole = sessionUserRole.isEmpty ? 'cashier' : sessionUserRole;
    });
  }

  void refreshMenus() {
    setState(() {
      loadMenus();
    });
  }

  void addToCart(Map<String, dynamic> menu) {
    if (_isCheckoutProcessing || _isBluetoothPrintProcessing) return;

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
    if (_isCheckoutProcessing || _isBluetoothPrintProcessing) return;

    setState(() {
      item.qty += 1;
    });
  }

  void decreaseQty(CartItem item) {
    if (_isCheckoutProcessing || _isBluetoothPrintProcessing) return;

    setState(() {
      if (item.qty > 1) {
        item.qty -= 1;
      } else {
        cart.remove(item);
      }
    });
  }

  void removeItem(CartItem item) {
    if (_isCheckoutProcessing || _isBluetoothPrintProcessing) return;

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
      MaterialPageRoute(builder: (_) => const MenuPage()),
    );

    refreshMenus();
  }

  Future<void> openOrderHistory() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OrderHistoryPage()),
    );
  }

  Future<void> openReportPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ReportPage()),
    );
  }

  Future<void> openSettingsPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsPage()),
    );

    await loadAppInfo();
  }

  Future<void> openUsersPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const UsersPage()),
    );
  }

  Future<void> openPrinterPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PrinterPage()),
    );
  }

  Future<void> logoutUser() async {
    if (_isCheckoutProcessing ||
        _isPaymentDialogOpen ||
        _isSuccessDialogOpen ||
        _isBluetoothPrintProcessing) {
      return;
    }

    final shouldLogout = await showDialog<bool>(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: const Text('Logout'),
              content: const Text('Keluar dari akun sekarang?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Keluar'),
                ),
              ],
            );
          },
        ) ??
        false;

    if (!shouldLogout) return;

    await DatabaseHelper.instance.clearActiveUserSession();

    if (!mounted) return;

    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  Future<void> showReceiptPreviewByOrderId(int orderId) async {
    final order = await DatabaseHelper.instance.getOrderById(orderId);
    if (order == null || !mounted) return;

    final items = await DatabaseHelper.instance.getOrderItemsByOrderId(orderId);
    if (!mounted) return;

    final receiptText = await ReceiptService.buildReceiptText(
      order: order,
      items: items,
    );

    if (!mounted) return;

    await showDialog(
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

  Future<void> printReceiptBluetooth(
    int orderId, {
    bool showSuccessMessage = true,
    bool showFailureMessage = true,
  }) async {
    if (_isBluetoothPrintProcessing) return;

    setState(() {
      _isBluetoothPrintProcessing = true;
    });

    try {
      final settings = await DatabaseHelper.instance.getAppSettings();
      final printerMac = settings['printer_mac'].toString().trim();

      if (printerMac.isEmpty) {
        if (mounted && showFailureMessage) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Printer Bluetooth belum dipilih')),
          );
        }
        return;
      }

      bool connected = await PrinterService.isConnected();
      if (!connected) {
        connected = await PrinterService.connect(printerMac);
      }

      if (!connected) {
        if (mounted && showFailureMessage) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gagal konek ke printer Bluetooth')),
          );
        }
        return;
      }

      final result = await PrinterService.printOrderById(orderId);

      if (!mounted) return;

      if (result) {
        if (showSuccessMessage) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Struk berhasil dicetak')),
          );
        }
      } else {
        if (showFailureMessage) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gagal mencetak struk')),
          );
        }
      }
    } finally {
      if (!mounted) return;

      setState(() {
        _isBluetoothPrintProcessing = false;
      });
    }
  }

  Future<void> _showCheckoutSuccessDialog({
    required String invoiceNumber,
    required String paymentMethod,
    required int amountPaid,
    required int changeAmount,
    required int jumlahItem,
    required int totalBayar,
    required int orderId,
    required bool autoPrintEnabled,
  }) async {
    if (!mounted) return;
    if (_isSuccessDialogOpen) return;

    _isSuccessDialogOpen = true;
    _CheckoutDialogAction result = const _CheckoutDialogAction();

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Checkout Berhasil'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Invoice: $invoiceNumber'),
              const SizedBox(height: 8),
              Text('User: $activeUserName'),
              const SizedBox(height: 8),
              Text('Role: ${isAdmin ? 'Admin' : 'Kasir'}'),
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
              if (autoPrintEnabled) ...[
                const SizedBox(height: 12),
                const Text(
                  'Auto print aktif. Jika tidak pilih aksi lain, struk akan dicetak setelah dialog ditutup.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                result = const _CheckoutDialogAction(openPreview: true);
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Preview Struk'),
            ),
            TextButton(
              onPressed: () {
                result = const _CheckoutDialogAction(printBluetooth: true);
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Print Bluetooth'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );

    _isSuccessDialogOpen = false;

    if (!mounted) return;

    if (result.openPreview) {
      await showReceiptPreviewByOrderId(orderId);
      return;
    }

    if (result.printBluetooth) {
      await printReceiptBluetooth(orderId);
      return;
    }

    if (autoPrintEnabled) {
      await printReceiptBluetooth(
        orderId,
        showSuccessMessage: false,
        showFailureMessage: true,
      );
    }
  }

  Future<void> completeCheckout({
    required String paymentMethod,
    required int amountPaid,
    required int changeAmount,
  }) async {
    if (_isCheckoutProcessing) return;
    if (cart.isEmpty) return;

    setState(() {
      _isCheckoutProcessing = true;
    });

    try {
      final currentCart = cart.map((item) {
        return {
          'menu_id': item.menuId,
          'menu_name': item.name,
          'price': item.price,
          'qty': item.qty,
          'subtotal': item.subtotal,
        };
      }).toList();

      final currentTotalAmount = totalAmount;
      final currentTotalItems = totalItems;
      final invoiceNumber = generateInvoiceNumber();
      final settings = await DatabaseHelper.instance.getAppSettings();
      final autoPrintEnabled =
          (settings['auto_print_receipt'] as num?)?.toInt() == 1;

      final orderId = await DatabaseHelper.instance.createOrder(
        invoiceNumber: invoiceNumber,
        totalAmount: currentTotalAmount,
        totalItem: currentTotalItems,
        paymentMethod: paymentMethod,
        amountPaid: amountPaid,
        changeAmount: changeAmount,
        cashierName: activeUserName,
        items: currentCart,
      );

      if (!mounted) return;

      setState(() {
        cart.clear();
        _isCheckoutProcessing = false;
      });

      await _showCheckoutSuccessDialog(
        invoiceNumber: invoiceNumber,
        paymentMethod: paymentMethod,
        amountPaid: amountPaid,
        changeAmount: changeAmount,
        jumlahItem: currentTotalItems,
        totalBayar: currentTotalAmount,
        orderId: orderId,
        autoPrintEnabled: autoPrintEnabled,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isCheckoutProcessing = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Checkout gagal: $e')),
      );
    }
  }

  Future<void> showPaymentDialog() async {
    if (cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Keranjang masih kosong')),
      );
      return;
    }

    if (_isPaymentDialogOpen ||
        _isCheckoutProcessing ||
        _isSuccessDialogOpen ||
        _isBluetoothPrintProcessing) {
      return;
    }

    _isPaymentDialogOpen = true;
    final TextEditingController amountPaidController = TextEditingController();

    try {
      final paymentResult = await showDialog<Map<String, dynamic>>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          String paymentMethod = 'CASH';
          bool isSubmitting = false;
          String? errorText;

          return StatefulBuilder(
            builder: (context, setStateDialog) {
              final int amountPaid = paymentMethod == 'QRIS'
                  ? totalAmount
                  : int.tryParse(amountPaidController.text) ?? 0;

              final int changeAmount = amountPaid - totalAmount;
              final bool isCash = paymentMethod == 'CASH';

              Future<void> submit() async {
                if (isSubmitting) return;

                final int finalAmountPaid = paymentMethod == 'QRIS'
                    ? totalAmount
                    : int.tryParse(amountPaidController.text) ?? 0;

                final int finalChange = finalAmountPaid - totalAmount;

                if (paymentMethod == 'CASH') {
                  if (amountPaidController.text.trim().isEmpty) {
                    setStateDialog(() {
                      errorText = 'Uang pembeli wajib diisi';
                    });
                    return;
                  }

                  if (finalAmountPaid < totalAmount) {
                    setStateDialog(() {
                      errorText = 'Uang pembeli kurang';
                    });
                    return;
                  }
                }

                setStateDialog(() {
                  isSubmitting = true;
                  errorText = null;
                });

                if (!dialogContext.mounted) return;

                Navigator.of(dialogContext).pop({
                  'payment_method': paymentMethod,
                  'amount_paid': finalAmountPaid,
                  'change_amount': finalChange < 0 ? 0 : finalChange,
                });
              }

              return AlertDialog(
                title: const Text('Pembayaran'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('User aktif: $activeUserName'),
                      const SizedBox(height: 4),
                      Text('Role: ${isAdmin ? 'Admin' : 'Kasir'}'),
                      const SizedBox(height: 12),
                      Text('Total bayar: ${formatRupiah(totalAmount)}'),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        value: paymentMethod,
                        decoration: const InputDecoration(
                          labelText: 'Metode Pembayaran',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                          DropdownMenuItem(value: 'QRIS', child: Text('QRIS')),
                        ],
                        onChanged: isSubmitting
                            ? null
                            : (value) {
                                setStateDialog(() {
                                  paymentMethod = value!;
                                  errorText = null;
                                  if (paymentMethod == 'QRIS') {
                                    amountPaidController.text =
                                        totalAmount.toString();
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
                        enabled: isCash && !isSubmitting,
                        decoration: InputDecoration(
                          labelText: isCash
                              ? 'Uang Pembeli'
                              : 'Nominal Pembayaran QRIS',
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          setStateDialog(() {
                            errorText = null;
                          });
                        },
                        onFieldSubmitted: (_) {
                          submit();
                        },
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Kembalian: ${formatRupiah(changeAmount < 0 ? 0 : changeAmount)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      if (paymentMethod == 'QRIS')
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'Pembayaran QRIS diproses di luar aplikasi. Di aplikasi ini hanya dicatat sebagai lunas sesuai total transaksi.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      if (errorText != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          errorText!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ],
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isSubmitting
                        ? null
                        : () => Navigator.of(dialogContext).pop(),
                    child: const Text('Batal'),
                  ),
                  ElevatedButton(
                    onPressed: isSubmitting ? null : submit,
                    child: isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Proses Checkout'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (!mounted || paymentResult == null) return;

      await completeCheckout(
        paymentMethod: paymentResult['payment_method'].toString(),
        amountPaid: (paymentResult['amount_paid'] as num).toInt(),
        changeAmount: (paymentResult['change_amount'] as num).toInt(),
      );
    } finally {
      amountPaidController.dispose();
      _isPaymentDialogOpen = false;
    }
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
          onTap: (_isCheckoutProcessing || _isBluetoothPrintProcessing)
              ? null
              : () => addToCart(item),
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
                    style: const TextStyle(color: Colors.grey),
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
                      onPressed:
                          (_isCheckoutProcessing || _isBluetoothPrintProcessing)
                              ? null
                              : () => addToCart(item),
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
    final disableAction = _isCheckoutProcessing ||
        _isPaymentDialogOpen ||
        _isSuccessDialogOpen ||
        _isBluetoothPrintProcessing;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.brown.shade50,
        border: Border(
          left: BorderSide(color: Colors.brown.shade200),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Keranjang',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
              Chip(
                label: Text(
                  '$activeUserName • ${isAdmin ? 'Admin' : 'Kasir'}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: cart.isEmpty
                ? const Center(child: Text('Belum ada pesanan'))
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
                                    onPressed: disableAction
                                        ? null
                                        : () => decreaseQty(item),
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                    ),
                                  ),
                                  Text(
                                    item.qty.toString(),
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                  IconButton(
                                    onPressed: disableAction
                                        ? null
                                        : () => increaseQty(item),
                                    icon: const Icon(
                                      Icons.add_circle_outline,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    formatRupiah(item.subtotal),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: disableAction
                                        ? null
                                        : () => removeItem(item),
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
              onPressed: disableAction ? null : showPaymentDialog,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: (_isCheckoutProcessing || _isBluetoothPrintProcessing)
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Checkout'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  PopupMenuButton<String> buildMoreMenu() {
    return PopupMenuButton<String>(
      onSelected: (value) async {
        switch (value) {
          case 'settings':
            await openSettingsPage();
            break;
          case 'printer':
            await openPrinterPage();
            break;
          case 'users':
            await openUsersPage();
            break;
          case 'menus':
            await openMenuManagement();
            break;
          case 'history':
            await openOrderHistory();
            break;
          case 'reports':
            await openReportPage();
            break;
          case 'refresh':
            refreshMenus();
            break;
          case 'logout':
            await logoutUser();
            break;
        }
      },
      itemBuilder: (context) {
        final items = <PopupMenuEntry<String>>[];

        if (isAdmin) {
          items.add(
            const PopupMenuItem(
              value: 'settings',
              child: Text('Pengaturan Toko'),
            ),
          );
          items.add(
            const PopupMenuItem(
              value: 'printer',
              child: Text('Printer Bluetooth'),
            ),
          );
          items.add(
            const PopupMenuItem(
              value: 'users',
              child: Text('Manajemen Akun Kasir'),
            ),
          );
          items.add(
            const PopupMenuItem(
              value: 'menus',
              child: Text('Manajemen Menu'),
            ),
          );
          items.add(
            const PopupMenuItem(
              value: 'reports',
              child: Text('Laporan Penjualan'),
            ),
          );
        }

        items.add(
          const PopupMenuItem(
            value: 'history',
            child: Text('Riwayat Transaksi'),
          ),
        );
        items.add(
          const PopupMenuItem(
            value: 'refresh',
            child: Text('Refresh Menu'),
          ),
        );
        items.add(const PopupMenuDivider());
        items.add(
          const PopupMenuItem(
            value: 'logout',
            child: Text('Logout'),
          ),
        );

        return items;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= 900;

        return Scaffold(
          appBar: AppBar(
            title: Text(storeName),
            actions: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '$activeUserName (${isAdmin ? 'Admin' : 'Kasir'})',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              buildMoreMenu(),
            ],
          ),
          body: FutureBuilder<List<Map<String, dynamic>>>(
            future: futureMenus,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(child: Text('Terjadi error: ${snapshot.error}'));
              }

              final menus = snapshot.data ?? [];

              if (menus.isEmpty) {
                return const Center(child: Text('Belum ada menu aktif'));
              }

              if (isTablet) {
                return Row(
                  children: [
                    Expanded(flex: 3, child: buildMenuGrid(menus, true)),
                    SizedBox(width: 360, child: buildCartPanel()),
                  ],
                );
              }

              return Column(
                children: [
                  Expanded(child: buildMenuGrid(menus, false)),
                  SizedBox(height: 320, child: buildCartPanel()),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
