import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// Pure-Dart E.164 phone number normalizer built on `phone_numbers_parser` v9.
/// Rejects unknown, private, withheld, alphabetic sender IDs, and shortcodes.
class PhoneNormalizer {
  const PhoneNormalizer();

  static final RegExp _e164Regex = RegExp(r'^\+[1-9][0-9]{6,14}$');
  static final RegExp _digitsOnlyRegex = RegExp(r'^[0-9]+$');

  /// Normalizes a raw caller string to strict E.164 format (e.g. `+919876543210`).
  /// Returns `null` if the input is empty, private, withheld, a shortcode (< 7 digits),
  /// or cannot be resolved to a valid international E.164 number.
  String? normalizeToE164(
    String? rawNumber, {
    String defaultCountryIso = 'IN',
  }) {
    if (rawNumber == null) return null;

    final trimmed = rawNumber.trim();
    if (trimmed.isEmpty) return null;

    final lower = trimmed.toLowerCase();
    if (lower == 'unknown' ||
        lower == 'private' ||
        lower == 'restricted' ||
        lower == 'anonymous' ||
        lower == 'withheld' ||
        lower == 'unavailable') {
      return null;
    }

    // Reject alphanumeric sender IDs (e.g. "VM-HDFCBK") immediately.
    final strippedFormatting = trimmed.replaceAll(RegExp(r'[\s\-\(\)\.]'), '');
    if (strippedFormatting.startsWith('+')) {
      final afterPlus = strippedFormatting.substring(1);
      if (!_digitsOnlyRegex.hasMatch(afterPlus) || afterPlus.length < 7) {
        return null;
      }
    } else if (!_digitsOnlyRegex.hasMatch(strippedFormatting) ||
        strippedFormatting.length < 7) {
      // Shortcodes such as 100, 112, 121, 56767 or carrier codes are skipped.
      return null;
    }

    try {
      final isoCode = _resolveIsoCode(defaultCountryIso);
      final parsed = PhoneNumber.parse(
        strippedFormatting,
        callerCountry: isoCode,
      );
      if (!parsed.isValid()) {
        return null;
      }
      final e164 = parsed.international;
      return _e164Regex.hasMatch(e164) ? e164 : null;
    } catch (_) {
      return null;
    }
  }

  /// Strict E.164 format check for already-normalized database keys.
  bool isValidE164(String value) => _e164Regex.hasMatch(value);

  IsoCode _resolveIsoCode(String code) {
    final normalized = code.trim().toUpperCase();
    for (final iso in IsoCode.values) {
      if (iso.name == normalized) return iso;
    }
    return IsoCode.IN;
  }
}
