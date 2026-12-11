import { currencyMismatch, parseAmount } from './index';

const a = (text: string, locale: string, currency: string) => parseAmount(text, { locale, currency }).amount;

describe('đợt 2: tiếng Pháp', () => {
  it.each([
    ['Marie vingt euros', 20],
    ['Pierre cinquante euros', 50],
    ['Luc cent euros', 100],
    ['Anne deux cents euros', 200],
    ['Paul deux cent cinquante euros', 250],
    ['Jean quatre-vingt-dix euros', 90],
    ['Léa soixante-dix euros', 70],
    ['Hugo vingt et un euros', 21],
    ['Zoé mille euros', 1000],
    ['Tom mille cinq cents euros', 1500],
    ['Ines deux mille euros', 2000],
    ['Max 50 euros', 50],
  ])('"%s" -> %i EUR', (text, expected) => {
    expect(a(text, 'fr-FR', 'EUR')).toBe(expected);
  });
});

describe('đợt 2: tiếng Đức', () => {
  it.each([
    ['Anna zwanzig Euro', 20],
    ['Peter fünfzig Euro', 50],
    ['Hans hundert Euro', 100],
    ['Uwe zweihundertfünfzig Euro', 250],
    ['Eva fünfundzwanzig Euro', 25],
    ['Karl eintausend Euro', 1000],
    ['Lisa zweitausendfünfhundert Euro', 2500],
    ['Jan dreihundert Euro', 300],
    ['Nina einhundert Euro', 100],
    ['Tim 75 Euro', 75],
  ])('"%s" -> %i EUR', (text, expected) => {
    expect(a(text, 'de-DE', 'EUR')).toBe(expected);
  });
});

describe('đợt 2: tiếng Tây Ban Nha', () => {
  it.each([
    ['Carlos veinte euros', 20],
    ['María cincuenta euros', 50],
    ['Juan cien euros', 100],
    ['Pedro doscientos euros', 200],
    ['Luis ciento cincuenta euros', 150],
    ['Ana veinticinco euros', 25],
    ['Rosa mil euros', 1000],
    ['Pablo dos mil quinientos euros', 2500],
    ['Elena treinta y cinco euros', 35],
    ['Sara 40 euros', 40],
  ])('"%s" -> %i EUR', (text, expected) => {
    expect(a(text, 'es-ES', 'EUR')).toBe(expected);
  });
});

describe('đợt 2: tiếng Bồ Đào Nha', () => {
  it.each([
    ['João vinte euros', 20],
    ['Maria cinquenta euros', 50],
    ['Pedro cem euros', 100],
    ['Rui duzentos euros', 200],
    ['Ana cento e cinquenta euros', 150],
    ['Rita vinte e cinco euros', 25],
    ['Tiago mil euros', 1000],
    ['Inês dois mil e quinhentos euros', 2500],
    ['Paulo quinhentos reais', 500],
    ['Eva 30 euros', 30],
  ])('"%s" -> %i', (text, expected) => {
    expect(a(text, 'pt-BR', 'EUR')).toBe(expected);
  });
});

describe('đợt 2: tiếng Ý', () => {
  it.each([
    ['Marco venti euro', 20],
    ['Giulia cinquanta euro', 50],
    ['Luca cento euro', 100],
    ['Anna duecento euro', 200],
    ['Paolo duecentocinquanta euro', 250],
    ['Sara venticinque euro', 25],
    ['Dino ventotto euro', 28],
    ['Elena mille euro', 1000],
    ['Franco duemila euro', 2000],
    ['Gina mille cinquecento euro', 1500],
    ['Pino 60 euro', 60],
  ])('"%s" -> %i EUR', (text, expected) => {
    expect(a(text, 'it-IT', 'EUR')).toBe(expected);
  });
});

describe('đợt 2: tiếng Thổ Nhĩ Kỳ', () => {
  it.each([
    ['Ahmet yirmi lira', 20],
    ['Ayşe elli lira', 50],
    ['Mehmet yüz lira', 100],
    ['Fatma iki yüz lira', 200],
    ['Ali beş yüz lira', 500],
    ['Zeynep bin lira', 1000],
    ['Can iki bin beş yüz lira', 2500],
    ['Elif yüz elli lira', 150],
    ['Emre 75 TL', 75],
    ['Deniz yirmi beş lira', 25],
  ])('"%s" -> %i TRY', (text, expected) => {
    expect(a(text, 'tr-TR', 'TRY')).toBe(expected);
  });
});

describe('đợt 2: tiếng Nga', () => {
  it.each([
    ['Иван двадцать рублей', 20],
    ['Мария пятьдесят рублей', 50],
    ['Пётр сто рублей', 100],
    ['Анна двести рублей', 200],
    ['Олег пятьсот рублей', 500],
    ['Ольга тысяча рублей', 1000],
    ['Сергей две тысячи рублей', 2000],
    ['Наталья пять тысяч рублей', 5000],
    ['Дмитрий двадцать пять тысяч рублей', 25000],
    ['Игорь полторы тысячи рублей', 1500],
    ['Ирина 3000 руб', 3000],
  ])('"%s" -> %i RUB', (text, expected) => {
    expect(a(text, 'ru-RU', 'RUB')).toBe(expected);
  });
});

describe('đợt 2: ar / fa chỉ đọc chữ số (LLM đọc số bằng chữ)', () => {
  it('chữ số Ả Rập và Ba Tư', () => {
    expect(a('محمد ٥٠٠ ريال', 'ar-SA', 'SAR')).toBe(500);
    expect(a('علی ۲۰۰۰ تومان', 'fa-IR', 'IRR')).toBe(2000);
    expect(a('محمد 300', 'ar', 'SAR')).toBe(300);
  });
  it('không số -> null', () => {
    expect(a('محمد', 'ar', 'SAR')).toBeNull();
  });
});

describe('đợt 2: currencyMismatch', () => {
  it('khớp / không khớp', () => {
    expect(currencyMismatch('Ahmet yirmi lira', 'TRY')).toBe(false);
    expect(currencyMismatch('Ahmet yirmi lira', 'EUR')).toBe(true);
    expect(currencyMismatch('Иван двадцать рублей', 'RUB')).toBe(false);
    expect(currencyMismatch('Carlos veinte dólares', 'EUR')).toBe(true);
    expect(currencyMismatch('Marie vingt euros', 'EUR')).toBe(false);
  });
  it('"try"/"real" trong câu tiếng Anh không phải tiền', () => {
    expect(currencyMismatch('Tom try twenty', 'USD')).toBe(false);
    expect(currencyMismatch('Tom real twenty', 'USD')).toBe(false);
  });
});
