import '../database/database_helper.dart';
import '../utils/currency_helper.dart';
import '../utils/date_helper.dart';

class ReceiptService {
  static Future<String> buildReceiptText({
    required Map<String, dynamic> order,
    required List<Map<String, dynamic>> items,
  }) async {
    final settings = await DatabaseHelper.instance.getAppSettings();
    const width = 32;
    final buffer = StringBuffer();

    buffer.writeln(_center(settings['store_name'].toString(), width));
    buffer.writeln(_center(settings['store_address'].toString(), width));
    buffer.writeln(_center(settings['store_phone'].toString(), width));
    buffer.writeln(_line(width));
    buffer.writeln(_pair('Invoice', order['invoice_number'].toString(), width));
    buffer.writeln(
      _pair('Tanggal', formatDateTime(order['created_at'].toString()), width),
    );
    buffer.writeln(
      _pair(
        'Kasir',
        (order['cashier_name']?.toString().trim().isEmpty ?? true)
            ? '-'
            : order['cashier_name'].toString(),
        width,
      ),
    );
    buffer.writeln(_pair('Bayar', order['payment_method'].toString(), width));
    buffer.writeln(_line(width));

    for (final item in items) {
      final qty = (item['qty'] as num).toInt();
      final price = (item['price'] as num).toInt();
      final subtotal = (item['subtotal'] as num).toInt();
      final title = item['menu_name'].toString();

      buffer.writeln(title);
      buffer.writeln(
        _pair(
          '$qty x ${formatRupiah(price)}',
          formatRupiah(subtotal),
          width,
        ),
      );
    }

    buffer.writeln(_line(width));
    buffer.writeln(
      _pair(
        'Total Item',
        order['total_item'].toString(),
        width,
      ),
    );
    buffer.writeln(
      _pair(
        'Total',
        formatRupiah((order['total_amount'] as num).toInt()),
        width,
      ),
    );
    buffer.writeln(
      _pair(
        'Dibayar',
        formatRupiah((order['amount_paid'] as num).toInt()),
        width,
      ),
    );
    buffer.writeln(
      _pair(
        'Kembali',
        formatRupiah((order['change_amount'] as num).toInt()),
        width,
      ),
    );
    buffer.writeln(_line(width));
    buffer.writeln(_center(settings['receipt_footer'].toString(), width));

    return buffer.toString();
  }

  static String _line(int width) {
    return List.filled(width, '-').join();
  }

  static String _center(String text, int width) {
    final clean = text.trim();
    if (clean.isEmpty) return '';
    if (clean.length >= width) return clean;

    final totalSpace = width - clean.length;
    final leftSpace = totalSpace ~/ 2;
    final rightSpace = totalSpace - leftSpace;

    return '${List.filled(leftSpace, ' ').join()}$clean${List.filled(rightSpace, ' ').join()}';
  }

  static String _pair(String left, String right, int width) {
    final leftText = left.trim();
    final rightText = right.trim();
    final availableLeft = width - rightText.length - 1;

    if (availableLeft <= 0) {
      return '$leftText $rightText';
    }

    final clippedLeft = leftText.length > availableLeft
        ? leftText.substring(0, availableLeft)
        : leftText;
    final spaces = width - clippedLeft.length - rightText.length;

    return '$clippedLeft${List.filled(spaces, ' ').join()}$rightText';
  }
}
