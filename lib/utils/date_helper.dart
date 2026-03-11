import 'package:intl/intl.dart';

final DateFormat _dateTimeFormatter = DateFormat('dd-MM-yyyy HH:mm');
final DateFormat _dateOnlyFormatter = DateFormat('dd-MM-yyyy');
final DateFormat _fileNameFormatter = DateFormat('yyyyMMdd_HHmmss');

String formatDateTime(String isoString) {
  final dateTime = DateTime.parse(isoString).toLocal();
  return _dateTimeFormatter.format(dateTime);
}

String formatDateOnly(DateTime dateTime) {
  return _dateOnlyFormatter.format(dateTime);
}

String formatFileNameDate(DateTime dateTime) {
  return _fileNameFormatter.format(dateTime);
}

String formatDateRange(DateTime startDate, DateTime endDateExclusive) {
  final endDate = endDateExclusive.subtract(const Duration(days: 1));
  return '${formatDateOnly(startDate)} s/d ${formatDateOnly(endDate)}';
}
