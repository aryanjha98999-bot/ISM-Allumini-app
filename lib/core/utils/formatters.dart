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

String formatIndianNumber(int n) {
  final s = n.toString();
  if (s.length <= 3) return s;
  final last3 = s.substring(s.length - 3);
  final remaining = s.substring(0, s.length - 3);
  final buffer = StringBuffer();
  for (int i = 0; i < remaining.length; i++) {
    if (i > 0 && (remaining.length - i) % 2 == 0) {
      buffer.write(',');
    }
    buffer.write(remaining[i]);
  }
  buffer.write(',');
  buffer.write(last3);
  return buffer.toString();
}

String numberToIndianWords(int n) {
  if (n <= 0) return 'Zero Rupees';
  final units = [
    '',
    'One',
    'Two',
    'Three',
    'Four',
    'Five',
    'Six',
    'Seven',
    'Eight',
    'Nine',
    'Ten',
    'Eleven',
    'Twelve',
    'Thirteen',
    'Fourteen',
    'Fifteen',
    'Sixteen',
    'Seventeen',
    'Eighteen',
    'Nineteen'
  ];
  final tens = [
    '',
    '',
    'Twenty',
    'Thirty',
    'Forty',
    'Fifty',
    'Sixty',
    'Seventy',
    'Eighty',
    'Ninety'
  ];

  String convertBelowThousand(int num) {
    String res = '';
    if (num >= 100) {
      res += '${units[num ~/ 100]} Hundred ';
      num %= 100;
    }
    if (num >= 20) {
      res += '${tens[num ~/ 10]} ';
      num %= 10;
    }
    if (num > 0) {
      res += '${units[num]} ';
    }
    return res.trim();
  }

  int temp = n;
  String words = '';

  final crore = temp ~/ 10000000;
  temp %= 10000000;
  if (crore > 0) {
    words += '${convertBelowThousand(crore)} Crore ';
  }

  final lakh = temp ~/ 100000;
  temp %= 100000;
  if (lakh > 0) {
    words += '${convertBelowThousand(lakh)} Lakh ';
  }

  final thousand = temp ~/ 1000;
  temp %= 1000;
  if (thousand > 0) {
    words += '${convertBelowThousand(thousand)} Thousand ';
  }

  if (temp > 0) {
    words += convertBelowThousand(temp);
  }

  return '${words.trim()} Rupees';
}
