import { bareThousands, currencyMismatch, langOf, parseAmount } from './index';

const a = (text: string, locale: string, currency: string) => parseAmount(text, { locale, currency }).amount;

describe('langOf / bareThousands', () => {
  it('nhận biết ngôn ngữ', () => {
    expect(langOf('ko-KR')).toBe('ko');
    expect(langOf('zh_TW')).toBe('zh');
    expect(langOf(undefined)).toBe('vi');
    expect(langOf('fr-FR')).toBe('fr');
    expect(langOf('ar-SA')).toBe('other');
  });
  it('luật nghìn chỉ cho VND/IDR', () => {
    expect(bareThousands('VND')).toBe(true);
    expect(bareThousands('IDR')).toBe(true);
    expect(bareThousands('USD')).toBe(false);
    expect(bareThousands(undefined)).toBe(true);
  });
});

describe('tiếng Việt với tiền khác VND (số trần = đúng số đơn vị)', () => {
  it('hai mươi đô la = 20 USD', () => {
    expect(a('Anh Nam hai mươi đô la', 'vi', 'USD')).toBe(20);
  });
  it('VND giữ luật cũ', () => {
    expect(a('Anh Nam năm trăm', 'vi', 'VND')).toBe(500_000);
    expect(a('Anh Nam hai triệu rưỡi', 'vi', 'VND')).toBe(2_500_000);
  });
});

describe('tiếng Anh', () => {
  it.each([
    ['Uncle Tom twenty dollars', 20],
    ['Aunt Mary fifty dollars', 50],
    ['John gave one hundred dollars', 100],
    ['Sarah two hundred and fifty', 250],
    ['Mike a hundred bucks', 100],
    ['Anna 5k', 5000],
    ['Bob 2.5k', 2500],
    ['Kim one thousand five hundred', 1500],
    ['Lee 1,500', 1500],
    ['Tom 20', 20],
    ['Dave two million', 2_000_000],
    ['Ann one and a half thousand', 1500],
  ])('"%s" -> %i USD', (text, expected) => {
    expect(a(text, 'en-US', 'USD')).toBe(expected);
  });
  it('tên chứa từ số không bị nhầm: "Uncle One" không có tiền', () => {
    expect(a('Uncle One', 'en', 'USD')).toBeNull();
  });
  it('tự sửa: lấy số cuối + multiple', () => {
    const r = parseAmount('Tom twenty dollars no wait thirty dollars', { locale: 'en', currency: 'USD' });
    expect(r.amount).toBe(30);
    expect(r.multiple).toBe(true);
  });
  it('VND + tiếng Anh: five hundred = 500.000', () => {
    expect(a('Lan five hundred', 'en', 'VND')).toBe(500_000);
    expect(a('Lan two million', 'en', 'VND')).toBe(2_000_000);
  });
});

describe('tiếng Hàn', () => {
  it.each([
    ['김민수 삼만 원', 30_000],
    ['박영희 오만원', 50_000],
    ['이철수 십만 원', 100_000],
    ['최지우 이십오만 원', 250_000],
    ['정다은 3만원', 30_000],
    ['강민호 30000원', 30_000],
    ['윤서연 삼만 오천 원', 35_000],
    ['한지민 백만 원', 1_000_000],
    ['오세훈 만 원', 10_000],
    ['이영희 오천 원', 5_000],
  ])('"%s" -> %i KRW', (text, expected) => {
    expect(a(text, 'ko-KR', 'KRW')).toBe(expected);
  });
  it('họ 이 / 오 / 구 không bị coi là số', () => {
    expect(a('이철수', 'ko', 'KRW')).toBeNull();
    expect(a('구민수', 'ko', 'KRW')).toBeNull();
  });
});

describe('tiếng Nhật', () => {
  it.each([
    ['田中さん 三万円', 30_000],
    ['佐藤さん 五千円', 5_000],
    ['鈴木さん 一万五千円', 15_000],
    ['高橋さん 10万円', 100_000],
    ['伊藤さん 二万円', 20_000],
    ['渡辺さん 10000円', 10_000],
    ['三浦さん 三万円', 30_000],
  ])('"%s" -> %i JPY', (text, expected) => {
    expect(a(text, 'ja-JP', 'JPY')).toBe(expected);
  });
  it('họ 三浦 / 千葉 không bị coi là số', () => {
    expect(a('三浦さん', 'ja', 'JPY')).toBeNull();
    expect(a('千葉さん', 'ja', 'JPY')).toBeNull();
  });
});

describe('tiếng Trung', () => {
  it.each([
    ['王先生 三万', 30_000],
    ['李阿姨 五十块', 50],
    ['张叔叔 两百元', 200],
    ['刘女士 一千二百块', 1_200],
    ['陈先生 一万五', 15_000],
    ['赵先生 2000元', 2_000],
    ['黄小姐 五千', 5_000],
    ['林先生 一百块钱', 100],
  ])('"%s" -> %i', (text, expected) => {
    expect(a(text, 'zh-CN', 'CNY')).toBe(expected);
  });
  it('phồn thể: 兩百元 / 一萬', () => {
    expect(a('王先生 兩百元', 'zh-TW', 'TWD')).toBe(200);
    expect(a('王先生 一萬元', 'zh-TW', 'TWD')).toBe(10_000);
  });
});

describe('tiếng Indonesia', () => {
  it.each([
    ['Pak Budi lima puluh ribu', 50_000],
    ['Bu Sari seratus ribu', 100_000],
    ['Mas Andi dua puluh lima ribu', 25_000],
    ['Mbak Dewi satu juta', 1_000_000],
    ['Pak Joko dua juta lima ratus ribu', 2_500_000],
    ['Bu Rina 50 ribu', 50_000],
    ['Pak Agus 50rb', 50_000],
    ['Bu Wati 1,5 juta', 1_500_000],
    ['Mas Eko Rp 50.000', 50_000],
    ['Pak Tono seratus ribu rupiah', 100_000],
    ['Mbak Lia goceng', 5_000],
    ['Bu Yanti sepuluh ribu', 10_000],
    ['Pak Hadi lima belas ribu', 15_000],
    ['Bu Tuti seribu', 1_000],
  ])('"%s" -> %i IDR', (text, expected) => {
    expect(a(text, 'id-ID', 'IDR')).toBe(expected);
  });
});

describe('ngôn ngữ chưa có bộ đọc riêng (đợt 2): chỉ chữ số', () => {
  it('fr: "Marie 20 euros", "Pierre 1.500", "Luc 2k"', () => {
    expect(a('Marie 20 euros', 'fr-FR', 'EUR')).toBe(20);
    expect(a('Pierre 1.500', 'fr', 'EUR')).toBe(1500);
    expect(a('Luc 2k', 'fr', 'EUR')).toBe(2000);
  });
  it('không có số -> null', () => {
    expect(a('Marie', 'fr', 'EUR')).toBeNull();
  });
});

describe('currencyMismatch', () => {
  it('khớp tiền sự kiện thì không cảnh báo', () => {
    expect(currencyMismatch('Tom twenty dollars', 'USD')).toBe(false);
    expect(currencyMismatch('김민수 삼만 원', 'KRW')).toBe(false);
    expect(currencyMismatch('田中さん 三万円', 'JPY')).toBe(false);
    expect(currencyMismatch('王先生 五十块', 'CNY')).toBe(false);
    expect(currencyMismatch('王先生 五十块', 'TWD')).toBe(false);
    expect(currencyMismatch('Pak Budi lima puluh ribu rupiah', 'IDR')).toBe(false);
    expect(currencyMismatch('Anh Nam hai triệu đồng', 'VND')).toBe(false);
  });
  it('nói tiền khác thì cảnh báo, không quy đổi', () => {
    expect(currencyMismatch('Tom twenty dollars', 'KRW')).toBe(true);
    expect(currencyMismatch('김민수 삼만 원', 'USD')).toBe(true);
    expect(currencyMismatch('田中さん 三万円', 'CNY')).toBe(true);
  });
  it('không nêu đơn vị thì không cảnh báo', () => {
    expect(currencyMismatch('Tom twenty', 'KRW')).toBe(false);
    expect(currencyMismatch('Anh Nam hai triệu', 'VND')).toBe(false);
  });
  it('"đô" tiếng Việt (nghe nhầm đồng) không phải đô la', () => {
    expect(currencyMismatch('Anh Nam hai triệu đô', 'VND')).toBe(false);
  });
});
