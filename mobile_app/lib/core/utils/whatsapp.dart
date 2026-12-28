/// A phone number as WhatsApp wants it: the country code and the digits
/// only (012-345 6789 → 60123456789; Malaysia when there is no code), or
/// null when it is not a phone number.
String? whatsAppNumber(String phone) {
  final text = phone.trim();
  var digits = text.replaceAll(RegExp(r'\D'), '');
  if (text.startsWith('+')) {
    // Already international.
  } else if (digits.startsWith('00')) {
    digits = digits.substring(2);
  } else if (digits.startsWith('0')) {
    digits = '6$digits';
  } else if (digits.startsWith('1') && digits.length <= 10) {
    // A Malaysian mobile typed without its 0 (12-345 6789).
    digits = '60$digits';
  }
  return RegExp(r'^\d{9,15}$').hasMatch(digits) ? digits : null;
}

/// Opens WhatsApp with [text]: in [phone]'s chat (from [whatsAppNumber]),
/// or, with no number, WhatsApp asks which contact to send it to.
Uri whatsAppLink(String text, {String? phone}) =>
    Uri.parse('https://wa.me/${phone ?? ''}?text=${Uri.encodeComponent(text)}');
