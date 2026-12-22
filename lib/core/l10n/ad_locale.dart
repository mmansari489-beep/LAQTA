/// Ad dialect and currency choices. Ids are what the proxy expects.
const adDialects = [
  'ar-SA',
  'ar-EG',
  'ar-LB',
  'ar-MA',
  'ar',
  'en-US',
  'en-GB',
  'fr',
  'es',
  'tr',
];

const adCurrencies = [
  'SAR',
  'AED',
  'KWD',
  'EGP',
  'MAD',
  'USD',
  'EUR',
  'GBP',
  'TRY',
];

String normalizeDialect(String? raw) {
  final value = (raw ?? '').trim();
  if (value == 'en') return 'en-US';
  if (adDialects.contains(value)) return value;
  return 'ar-SA';
}

String dialectLabel(String id, {required bool english}) {
  return switch (normalizeDialect(id)) {
    'ar-SA' => english ? 'Saudi / Gulf' : 'سعودي / خليجي',
    'ar-EG' => english ? 'Egyptian' : 'مصري',
    'ar-LB' => english ? 'Levantine' : 'شامي',
    'ar-MA' => english ? 'Moroccan' : 'مغربي',
    'ar' => english ? 'Modern Standard Arabic' : 'فصحى',
    'en-US' => english ? 'English (US)' : 'إنجليزي أمريكي',
    'en-GB' => english ? 'English (UK)' : 'إنجليزي بريطاني',
    'fr' => english ? 'French' : 'فرنسي',
    'es' => english ? 'Spanish' : 'إسباني',
    'tr' => english ? 'Turkish' : 'تركي',
    _ => id,
  };
}

String normalizeCurrency(String? raw) {
  final value = (raw ?? '').trim().toUpperCase();
  return adCurrencies.contains(value) ? value : 'SAR';
}

String currencyLabel(String code, {required bool english}) {
  final id = normalizeCurrency(code);
  if (english) return id;
  return switch (id) {
    'SAR' => 'ريال',
    'AED' => 'درهم',
    'KWD' => 'دينار',
    'EGP' => 'جنيه',
    'MAD' => 'درهم مغربي',
    'USD' => 'دولار',
    'EUR' => 'يورو',
    'GBP' => 'جنيه إسترليني',
    'TRY' => 'ليرة',
    _ => id,
  };
}

String priceLine(int price, String currency, {required bool english}) {
  final label = currencyLabel(currency, english: english);
  return english ? 'Price: $price $label' : 'السعر: $price $label';
}
