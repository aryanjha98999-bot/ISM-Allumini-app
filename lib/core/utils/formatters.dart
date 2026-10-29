import 'package:intl/intl.dart';

String fmtDate(DateTime? dt) {
  if (dt == null) return '-';
  return DateFormat('dd MMM yyyy').format(dt);
}

String fmtDateTime(DateTime? dt) {
  if (dt == null) return '-';
  return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
}

String fmtCurrency(num? amount) {
  if (amount == null) return '₹0.00';
  final f = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
  return f.format(amount);
}
