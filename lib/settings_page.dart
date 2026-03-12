import 'package:flutter/material.dart';

import 'database/database_helper.dart';
import 'printer_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final TextEditingController storeNameController = TextEditingController();
  final TextEditingController storeAddressController = TextEditingController();
  final TextEditingController storePhoneController = TextEditingController();
  final TextEditingController receiptFooterController = TextEditingController();
  final TextEditingController defaultCashierController =
      TextEditingController();

  bool isLoading = true;
  bool isSaving = false;
  bool autoPrintReceipt = false;

  String printerName = '';
  String printerMac = '';
  String printerPaperSize = '58';

  @override
  void initState() {
    super.initState();
    loadSettings();
  }

  @override
  void dispose() {
    storeNameController.dispose();
    storeAddressController.dispose();
    storePhoneController.dispose();
    receiptFooterController.dispose();
    defaultCashierController.dispose();
    super.dispose();
  }

  Future<void> loadSettings() async {
    final settings = await DatabaseHelper.instance.getAppSettings();

    if (!mounted) return;

    setState(() {
      storeNameController.text = settings['store_name'].toString();
      storeAddressController.text = settings['store_address'].toString();
      storePhoneController.text = settings['store_phone'].toString();
      receiptFooterController.text = settings['receipt_footer'].toString();
      defaultCashierController.text =
          settings['default_cashier_name'].toString();
      autoPrintReceipt = (settings['auto_print_receipt'] as num?)?.toInt() == 1;
      printerName = settings['printer_name'].toString();
      printerMac = settings['printer_mac'].toString();
      printerPaperSize = settings['printer_paper_size'].toString().isEmpty
          ? '58'
          : settings['printer_paper_size'].toString();
      isLoading = false;
    });
  }

  Future<void> openPrinterPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PrinterPage()),
    );

    await loadSettings();
  }

  Future<void> saveSettings() async {
    if (storeNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama toko wajib diisi')),
      );
      return;
    }

    if (defaultCashierController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Default nama kasir wajib diisi')),
      );
      return;
    }

    setState(() {
      isSaving = true;
    });

    await DatabaseHelper.instance.saveAppSettings(
      storeName: storeNameController.text,
      storeAddress: storeAddressController.text,
      storePhone: storePhoneController.text,
      receiptFooter: receiptFooterController.text,
      defaultCashierName: defaultCashierController.text,
      autoPrintReceipt: autoPrintReceipt,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Pengaturan toko berhasil disimpan')),
    );

    Navigator.pop(context, true);
  }

  Widget buildPrinterCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Printer Bluetooth',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 10),
            Text(
              printerName.trim().isEmpty
                  ? 'Belum ada printer dipilih'
                  : printerName,
            ),
            if (printerMac.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(printerMac),
            ],
            const SizedBox(height: 4),
            Text('Ukuran kertas: ${printerPaperSize} mm'),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: openPrinterPage,
                icon: const Icon(Icons.print),
                label: const Text('Pilih / Kelola Printer'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan Toko'),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextFormField(
                  controller: storeNameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Toko',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: storeAddressController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Alamat Toko',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: storePhoneController,
                  decoration: const InputDecoration(
                    labelText: 'No. HP / WhatsApp',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: defaultCashierController,
                  decoration: const InputDecoration(
                    labelText: 'Default Nama Kasir',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: receiptFooterController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Footer Struk',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  value: autoPrintReceipt,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Auto print struk'),
                  subtitle: const Text(
                    'Jika aktif, struk akan dicetak otomatis setelah checkout selesai.',
                  ),
                  onChanged: (value) {
                    setState(() {
                      autoPrintReceipt = value;
                    });
                  },
                ),
                const SizedBox(height: 8),
                buildPrinterCard(),
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: isSaving ? null : saveSettings,
                    child: isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Simpan Pengaturan'),
                  ),
                ),
              ],
            ),
    );
  }
}
