import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import 'database/database_helper.dart';
import 'services/printer_service.dart';

class PrinterPage extends StatefulWidget {
  const PrinterPage({super.key});

  @override
  State<PrinterPage> createState() => _PrinterPageState();
}

class _PrinterPageState extends State<PrinterPage> {
  bool isLoading = true;
  bool isRefreshing = false;
  bool isBusy = false;
  bool permissionGranted = false;
  bool bluetoothEnabled = false;
  bool connected = false;

  String selectedPrinterName = '';
  String selectedPrinterMac = '';
  String selectedPaperSize = '58';

  List<BluetoothInfo> devices = [];

  @override
  void initState() {
    super.initState();
    loadAll();
  }

  Future<void> loadAll() async {
    final settings = await DatabaseHelper.instance.getAppSettings();

    if (!mounted) return;

    setState(() {
      selectedPrinterName = settings['printer_name'].toString();
      selectedPrinterMac = settings['printer_mac'].toString();
      selectedPaperSize = settings['printer_paper_size'].toString().isEmpty
          ? '58'
          : settings['printer_paper_size'].toString();
    });

    await refreshDevices(showLoading: true);
  }

  Future<void> refreshDevices({bool showLoading = false}) async {
    if (showLoading) {
      setState(() {
        isLoading = true;
      });
    } else {
      setState(() {
        isRefreshing = true;
      });
    }

    try {
      final granted = await PrinterService.isBluetoothPermissionGranted();
      final enabled = await PrinterService.isBluetoothEnabled();
      final isConnected = await PrinterService.isConnected();

      List<BluetoothInfo> paired = [];
      if (granted && enabled) {
        paired = await PrinterService.getPairedDevices();
      }

      if (!mounted) return;

      setState(() {
        permissionGranted = granted;
        bluetoothEnabled = enabled;
        connected = isConnected;
        devices = paired;
      });
    } finally {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        isRefreshing = false;
      });
    }
  }

  Future<void> savePaperSize(String value) async {
    final newSize = value.trim().isEmpty ? '58' : value.trim();

    await DatabaseHelper.instance.savePrinterSettings(
      printerName: selectedPrinterName,
      printerMac: selectedPrinterMac,
      paperSize: newSize,
    );

    if (!mounted) return;

    setState(() {
      selectedPaperSize = newSize;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Ukuran kertas disimpan: ${newSize}mm')),
    );
  }

  Future<void> connectAndSelectPrinter(BluetoothInfo device) async {
    setState(() {
      isBusy = true;
    });

    try {
      final success = await PrinterService.connect(device.macAdress);

      if (!mounted) return;

      if (!success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal terhubung ke printer')),
        );
        return;
      }

      await DatabaseHelper.instance.savePrinterSettings(
        printerName: device.name,
        printerMac: device.macAdress,
        paperSize: selectedPaperSize,
      );

      if (!mounted) return;

      setState(() {
        selectedPrinterName = device.name;
        selectedPrinterMac = device.macAdress;
        connected = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Terhubung ke ${device.name}')),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        isBusy = false;
      });
    }
  }

  Future<void> disconnectPrinter() async {
    setState(() {
      isBusy = true;
    });

    try {
      await PrinterService.disconnect();

      if (!mounted) return;

      setState(() {
        connected = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Printer diputuskan')),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        isBusy = false;
      });
    }
  }

  Future<void> clearSavedPrinter() async {
    setState(() {
      isBusy = true;
    });

    try {
      await PrinterService.disconnect();
      await DatabaseHelper.instance.clearPrinterSettings();

      if (!mounted) return;

      setState(() {
        selectedPrinterName = '';
        selectedPrinterMac = '';
        connected = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Printer default dihapus')),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        isBusy = false;
      });
    }
  }

  Future<void> printTest() async {
    if (selectedPrinterMac.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih printer dulu')),
      );
      return;
    }

    setState(() {
      isBusy = true;
    });

    try {
      bool isConnected = await PrinterService.isConnected();

      if (!isConnected) {
        isConnected = await PrinterService.connect(selectedPrinterMac);
      }

      if (!isConnected) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal konek ke printer')),
        );
        return;
      }

      final settings = await DatabaseHelper.instance.getAppSettings();
      final result = await PrinterService.printTest(settings);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result ? 'Test print berhasil' : 'Test print gagal',
          ),
        ),
      );

      setState(() {
        connected = true;
      });
    } finally {
      if (!mounted) return;
      setState(() {
        isBusy = false;
      });
    }
  }

  Widget buildStatusCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Status Printer',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 10),
            Text(
                'Permission Bluetooth: ${permissionGranted ? 'OK' : 'Belum diizinkan'}'),
            const SizedBox(height: 6),
            Text('Bluetooth Device: ${bluetoothEnabled ? 'Aktif' : 'Mati'}'),
            const SizedBox(height: 6),
            Text(
                'Koneksi Printer: ${connected ? 'Terhubung' : 'Belum terhubung'}'),
            const SizedBox(height: 12),
            const Text(
              'Catatan: printer harus dipairing dulu dari menu Bluetooth HP / tablet.',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildSavedPrinterCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Printer Default',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 10),
            Text(
              selectedPrinterName.trim().isEmpty
                  ? 'Belum ada printer dipilih'
                  : selectedPrinterName,
            ),
            if (selectedPrinterMac.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(selectedPrinterMac),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: selectedPaperSize,
              decoration: const InputDecoration(
                labelText: 'Ukuran Kertas',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: '58', child: Text('58 mm')),
                DropdownMenuItem(value: '80', child: Text('80 mm')),
              ],
              onChanged: isBusy
                  ? null
                  : (value) {
                      if (value != null) {
                        savePaperSize(value);
                      }
                    },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isBusy ? null : printTest,
                    icon: const Icon(Icons.print),
                    label: const Text('Test Print'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isBusy ? null : disconnectPrinter,
                    icon: const Icon(Icons.link_off),
                    label: const Text('Disconnect'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: isBusy ? null : clearSavedPrinter,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Hapus Printer Default'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildDeviceList() {
    if (!permissionGranted) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Izin Bluetooth / Nearby devices belum aktif. Aktifkan izin aplikasi lalu buka halaman ini lagi.',
          ),
        ),
      );
    }

    if (!bluetoothEnabled) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Bluetooth di device masih mati. Nyalakan Bluetooth lalu refresh.',
          ),
        ),
      );
    }

    if (devices.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Belum ada printer paired yang ditemukan.',
          ),
        ),
      );
    }

    return Column(
      children: devices.map((device) {
        final isSelected = device.macAdress == selectedPrinterMac;

        return Card(
          child: ListTile(
            leading: const Icon(Icons.print),
            title: Text(device.name),
            subtitle: Text(device.macAdress),
            trailing: isSelected
                ? const Chip(label: Text('Dipilih'))
                : const Icon(Icons.chevron_right),
            onTap: isBusy ? null : () => connectAndSelectPrinter(device),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Printer Bluetooth'),
        actions: [
          IconButton(
            onPressed: isRefreshing || isBusy ? null : refreshDevices,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                buildStatusCard(),
                buildSavedPrinterCard(),
                const SizedBox(height: 8),
                const Text(
                  'Daftar Printer Paired',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                buildDeviceList(),
              ],
            ),
    );
  }
}
