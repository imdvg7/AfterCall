/// Maps ISO-3166-1 alpha-2 country codes to numeric calling prefixes
/// for lightweight offline E.164 normalization inside Android's Kotlin Worker.
String dialCodeForIso(String isoCode) {
  switch (isoCode.trim().toUpperCase()) {
    case 'IN':
      return '+91';
    case 'US':
    case 'CA':
      return '+1';
    case 'GB':
      return '+44';
    case 'AU':
      return '+61';
    case 'AE':
      return '+971';
    case 'SG':
      return '+65';
    case 'DE':
      return '+49';
    case 'FR':
      return '+33';
    case 'SA':
      return '+966';
    case 'ZA':
      return '+27';
    case 'NZ':
      return '+64';
    case 'MY':
      return '+60';
    case 'PK':
      return '+92';
    case 'BD':
      return '+880';
    case 'LK':
      return '+94';
    case 'NP':
      return '+977';
    default:
      return '+91';
  }
}
