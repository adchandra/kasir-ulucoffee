import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../database/database_helper.dart';
import '../utils/currency_helper.dart';
import '../utils/date_helper.dart';

class PrinterService {
  static Future<bool> isBluetoothPermissionGranted() async {
    return await PrintBluetoothThermal.isPermissionBluetoothGranted;
  }

  static Future<bool> isBluetoothEnabled() async {
    return await PrintBluetoothThermal.bluetoothEnabled;
  }

  static Future<bool> isConnected() async {
    return await PrintBluetoothThermal.connectionStatus;
  }

  static Future<List<BluetoothInfo>> getPairedDevices() async {
    return await PrintBluetoothThermal.pairedBluetooths;
  }

  static Future<bool> connect(String macAddress) async {
    if (macAddress.trim().isEmpty) return false;
    return await PrintBluetoothThermal.connect(
      macPrinterAddress: macAddress.trim(),
    );
  }

  static Future<bool> disconnect() async {
    return await PrintBluetoothThermal.disconnect;
  }

  static Future<bool> printTest(Map<String, dynamic> settings) async {
    final connected = await isConnected();
    if (!connected) return false;

    final bytes = await buildTestTicket(settings);
    return await PrintBluetoothThermal.writeBytes(bytes);
  }

  static Future<bool> printOrderById(int orderId) async {
    final order = await DatabaseHelper.instance.getOrderById(orderId);
    if (order == null) return false;

    final items = await DatabaseHelper.instance.getOrderItemsByOrderId(orderId);
    final settings = await DatabaseHelper.instance.getAppSettings();

    final connected = await isConnected();
    if (!connected) return false;

    final bytes = await buildReceiptTicket(
      order: order,
      items: items,
      settings: settings,
    );

    return await PrintBluetoothThermal.writeBytes(bytes);
  }

  static Future<List<int>> buildTestTicket(
      Map<String, dynamic> settings) async {
    final profile = await CapabilityProfile.load();
    final generator =
        Generator(_paperSize(settings['printer_paper_size']), profile);

    final bytes = <int>[];
    bytes.addAll(generator.reset());

    bytes.addAll(
      generator.text(
        settings['store_name'].toString(),
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size2,
        ),
      ),
    );

    bytes.addAll(
      generator.text(
        'TEST PRINT PRINTER',
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
        ),
      ),
    );

    bytes.addAll(
      generator.text(
        settings['store_address'].toString(),
        styles: const PosStyles(align: PosAlign.center),
      ),
    );

    final phone = settings['store_phone'].toString().trim();
    if (phone.isNotEmpty && phone != '-') {
      bytes.addAll(
        generator.text(
          phone,
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }

    bytes.addAll(generator.feed(1));
    bytes.addAll(
      generator.text(
        'Printer berhasil terhubung.',
        styles: const PosStyles(align: PosAlign.center),
      ),
    );
    bytes.addAll(
      generator.text(
        formatDateTime(DateTime.now().toIso8601String()),
        styles: const PosStyles(align: PosAlign.center),
      ),
    );

    bytes.addAll(generator.feed(3));
    return bytes;
  }

  static Future<List<int>> buildReceiptTicket({
    required Map<String, dynamic> order,
    required List<Map<String, dynamic>> items,
    required Map<String, dynamic> settings,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator =
        Generator(_paperSize(settings['printer_paper_size']), profile);

    final bytes = <int>[];
    bytes.addAll(generator.reset());

    bytes.addAll(
      generator.text(
        settings['store_name'].toString(),
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size2,
        ),
      ),
    );

    bytes.addAll(
      generator.text(
        settings['store_address'].toString(),
        styles: const PosStyles(align: PosAlign.center),
      ),
    );

    final phone = settings['store_phone'].toString().trim();
    if (phone.isNotEmpty && phone != '-') {
      bytes.addAll(
        generator.text(
          phone,
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }

    bytes.addAll(generator.feed(1));
    bytes.addAll(generator.hr());

    bytes.addAll(
      generator.text('Invoice : ${order['invoice_number']}'),
    );
    bytes.addAll(
      generator
          .text('Tanggal : ${formatDateTime(order['created_at'].toString())}'),
    );
    bytes.addAll(
      generator.text('Kasir   : ${order['cashier_name'] ?? '-'}'),
    );
    bytes.addAll(
      generator.text('Bayar   : ${order['payment_method']}'),
    );

    bytes.addAll(generator.hr());

    for (final item in items) {
      final qty = (item['qty'] as num).toInt();
      final price = (item['price'] as num).toInt();
      final subtotal = (item['subtotal'] as num).toInt();

      bytes.addAll(
        generator.text(
          item['menu_name'].toString(),
          styles: const PosStyles(bold: true),
        ),
      );

      bytes.addAll(
        generator.row([
          PosColumn(
            text: '$qty x ${formatRupiah(price)}',
            width: 7,
            styles: const PosStyles(align: PosAlign.left),
          ),
          PosColumn(
            text: formatRupiah(subtotal),
            width: 5,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]),
      );
    }

    bytes.addAll(generator.hr());

    bytes.addAll(
      generator.row([
        PosColumn(
          text: 'Total Item',
          width: 7,
          styles: const PosStyles(align: PosAlign.left),
        ),
        PosColumn(
          text: order['total_item'].toString(),
          width: 5,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]),
    );

    bytes.addAll(
      generator.row([
        PosColumn(
          text: 'Total',
          width: 7,
          styles: const PosStyles(align: PosAlign.left, bold: true),
        ),
        PosColumn(
          text: formatRupiah((order['total_amount'] as num).toInt()),
          width: 5,
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      ]),
    );

    bytes.addAll(
      generator.row([
        PosColumn(
          text: 'Dibayar',
          width: 7,
          styles: const PosStyles(align: PosAlign.left),
        ),
        PosColumn(
          text: formatRupiah((order['amount_paid'] as num).toInt()),
          width: 5,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]),
    );

    bytes.addAll(
      generator.row([
        PosColumn(
          text: 'Kembali',
          width: 7,
          styles: const PosStyles(align: PosAlign.left),
        ),
        PosColumn(
          text: formatRupiah((order['change_amount'] as num).toInt()),
          width: 5,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]),
    );

    bytes.addAll(generator.hr());

    final footer = settings['receipt_footer'].toString().trim();
    if (footer.isNotEmpty) {
      bytes.addAll(
        generator.text(
          footer,
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }

    bytes.addAll(
      generator.text(
        'Terima kasih',
        styles: const PosStyles(align: PosAlign.center, bold: true),
      ),
    );

    bytes.addAll(generator.feed(3));
    return bytes;
  }

  static PaperSize _paperSize(dynamic rawSize) {
    final size = rawSize?.toString().trim() ?? '58';
    return size == '80' ? PaperSize.mm80 : PaperSize.mm58;
  }
}
