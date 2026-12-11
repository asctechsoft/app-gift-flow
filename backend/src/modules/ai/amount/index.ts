import { fold } from '../../../common/text';
import { normalizeCurrency } from '../../../common/currency';
import { AmountParse, parseVnAmount } from '../vn-amount';
import { JA_SPEC, KO_SPEC, ZH_SPEC, parseCjkAmount } from './cjk';
import { parseGenericAmount, parseLatinAmount } from './latin';

/** Ngữ cảnh đọc số tiền: ngôn ngữ nói + tiền tệ của sự kiện (F-17, BR-48). */
export interface AmountCtx {
  /** BCP-47 ("ko-KR", "vi", "zh_TW"); thiếu = vi. */
  locale?: string | null;
  /** ISO 4217 của sự kiện; thiếu = VND. */
  currency?: string | null;
}

export type Lang = 'vi' | 'en' | 'ko' | 'ja' | 'zh' | 'id' | 'fr' | 'de' | 'es' | 'pt' | 'it' | 'tr' | 'ru' | 'other';
const LANGS = ['vi', 'en', 'ko', 'ja', 'zh', 'id', 'fr', 'de', 'es', 'pt', 'it', 'tr', 'ru'] as const;

export const langOf = (locale?: string | null): Lang => {
  const l = (locale ?? 'vi').toLowerCase().replace('_', '-').split('-')[0];
  return (LANGS as readonly string[]).includes(l) ? (l as Lang) : l === '' ? 'vi' : 'other';
};

/** Chỉ VND/IDR (mệnh giá lớn) mới có luật "số trần 10..999 = nghìn". */
export const bareThousands = (currency?: string | null): boolean => {
  const c = normalizeCurrency(currency);
  return c === 'VND' || c === 'IDR';
};

export function parseAmount(text: string, ctx: AmountCtx = {}): AmountParse {
  const lang = langOf(ctx.locale);
  const opts = { bareThousands: bareThousands(ctx.currency) };
  switch (lang) {
    case 'vi':
      return parseVnAmount(text, { bareExact: !opts.bareThousands });
    case 'en':
    case 'id':
    case 'fr':
    case 'de':
    case 'es':
    case 'pt':
    case 'it':
    case 'tr':
    case 'ru':
      return parseLatinAmount(text, lang, opts);
    case 'ko':
      return withBare(parseCjkAmount(text, KO_SPEC), opts.bareThousands);
    case 'ja':
      return withBare(parseCjkAmount(text, JA_SPEC), opts.bareThousands);
    case 'zh':
      return withBare(parseCjkAmount(text, ZH_SPEC), opts.bareThousands);
    default:
      return parseGenericAmount(text);
  }
}

/** CJK: số < 1000 không đơn vị chỉ nhân nghìn khi tiền là VND/IDR (hiếm: người nói tiếng Hàn ghi sự kiện VND). */
function withBare(r: AmountParse, bare: boolean): AmountParse {
  if (!bare || r.amount === null || r.amount >= 1000) return r;
  if (r.amount >= 10) return { ...r, amount: r.amount * 1000 };
  return { ...r, amount: null, ambiguous: true };
}

// ------------------------------------------------------------------ đơn vị tiền được nói ra

/** Họ tiền tệ tương thích với một từ đơn vị: nói "dollars" khớp mọi đồng dollar. */
const FAMILIES: Array<{ re: RegExp; codes: string[] }> = [
  { re: /(?:^|[^a-z])(?:dollars?|bucks?|usd)(?:$|[^a-z])|\$|달러|불(?:$|\s)|ドル|美元|美金|đ[ôồ] la|do la|\bdolar\b|\bd[oó]lares\b|\bdollari\b|\bdollaro\b|доллар|دلار|دولار/i, codes: ['USD', 'SGD', 'AUD', 'CAD', 'HKD', 'TWD'] },
  { re: /\beuros?\b|\beur\b|€|유로|ユーロ|欧元|歐元/i, codes: ['EUR'] },
  { re: /\bpounds?\b|\bquid\b|\bgbp\b|£|파운드|ポンド|英镑/i, codes: ['GBP'] },
  { re: /\by[eê]n\b|\bjpy\b|円|えん|엔(?:$|\s)|日元|日圆|日圓/i, codes: ['JPY'] },
  { re: /\bwon\b|\bkrw\b|₩|원|ウォン|韩元|韓元/i, codes: ['KRW'] },
  { re: /\byuan\b|\brmb\b|\bcny\b|위안|人民币|人民幣|元|块|塊|圆|圓|元/i, codes: ['CNY', 'TWD', 'HKD', 'JPY'] },
  { re: /\brupiah\b|\brp\b|\bidr\b|루피아|ルピア/i, codes: ['IDR'] },
  { re: /\bvnd\b|\bdong\b|đồng|₫|越南盾|동(?:$|\s)/i, codes: ['VND'] },
  { re: /\blira\b|\btl\b|₺/i, codes: ['TRY'] },
  { re: /рубл|\bруб\b|₽|\brub\b/i, codes: ['RUB'] },
  { re: /ريال|\briyals?\b|\bsar\b/i, codes: ['SAR'] },
  { re: /ریال|تومان|\btoman\b|\brial\b|\birr\b/i, codes: ['IRR'] },
  { re: /\breais\b|r\$/i, codes: ['BRL'] },
  { re: /\bbaht\b|\bthb\b|바트|バーツ|泰铢/i, codes: ['THB'] },
];

/**
 * Tìm đơn vị tiền người nói nêu ra. Trả về tập mã tương thích, hoặc null nếu không nêu.
 * "đô"/"đồ" đứng một mình KHÔNG nằm ở đây (mơ hồ với "đồng"); xử lý ở AiService.spokenForeignCurrency theo độ lớn số.
 */
export function spokenCurrencyCodes(text: string): string[] | null {
  const t = text.normalize('NFC');
  const hit = new Set<string>();
  for (const f of FAMILIES) if (f.re.test(t)) f.codes.forEach((c) => hit.add(c));
  // đ / d ngay sau số: đồng
  if (/\d\s?(?:đ|₫)(?:$|\s)/i.test(t)) hit.add('VND');
  void fold;
  return hit.size ? [...hit] : null;
}

/** Người nói nêu tiền KHÁC tiền của sự kiện? (không quy đổi - chỉ cảnh báo). */
export function currencyMismatch(text: string, eventCurrency?: string | null): boolean {
  const spoken = spokenCurrencyCodes(text);
  if (!spoken) return false;
  return !spoken.includes(normalizeCurrency(eventCurrency));
}
