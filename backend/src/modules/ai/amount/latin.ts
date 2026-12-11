import type { AmountParse } from '../vn-amount';
import { fold } from '../../../common/text';
import { DE, ES, FR, IT, PT, RU, TR, foldIntl, splitCompound, vocabOf } from './europe';

/**
 * Bộ đọc số tiền cho các ngôn ngữ chữ Latin (en, id) + số viết liền cho mọi ngôn ngữ (F-17).
 * Số trần luôn là đúng số đơn vị tiền; luật "10..999 = nghìn" chỉ áp dụng cho VND/IDR (xem [bareThousands]).
 */
export interface LatinOpts {
  /** VND/IDR: số trần 10..999 không đơn vị = nghìn ("lima puluh" = 50.000). */
  bareThousands: boolean;
}

type Mult = Record<string, number>;

export interface LangTable {
  /** từ chỉ số 0..19 và chục (nhỏ hơn 100) */
  units: Mult;
  /** 'hundred' kiểu: nhân nhóm hiện tại */
  hundred: string[];
  /** nghìn/triệu/tỷ... (cộng dồn vào tổng) */
  scales: Mult;
  /** từ đệm bị bỏ qua giữa các từ số */
  fillers: Set<string>;
  /** từ đơn vị tiền (kết thúc cụm số) */
  currency: Set<string>;
  /** "teens": hậu tố/tiền tố (id: belas, puluh) xử lý riêng */
  special?: 'id';
  /** Chuẩn hoá từ khoá (mặc định: fold tiếng Việt + lowercase). */
  norm?: (s: string) => string;
  /** Xử lý trước khi tách từ (vd. bỏ gạch nối, "quatre-vingt"). */
  prep?: (s: string) => string;
  /** Tách từ ghép bằng từ điển (de/it/es). */
  split?: boolean;
  /** tiếng lóng mệnh giá cố định */
  slang?: Mult;
}

const EN: LangTable = {
  units: {
    zero: 0, one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9, ten: 10,
    eleven: 11, twelve: 12, thirteen: 13, fourteen: 14, fifteen: 15, sixteen: 16, seventeen: 17,
    eighteen: 18, nineteen: 19, twenty: 20, thirty: 30, forty: 40, fifty: 50, sixty: 60, seventy: 70,
    eighty: 80, ninety: 90,
  },
  hundred: ['hundred'],
  scales: { thousand: 1_000, grand: 1_000, k: 1_000, million: 1_000_000, mil: 1_000_000, m: 1_000_000, billion: 1_000_000_000, b: 1_000_000_000 },
  fillers: new Set(['and', 'a']),
  currency: new Set([
    'dollar', 'dollars', 'buck', 'bucks', 'usd', 'euro', 'euros', 'eur', 'pound', 'pounds', 'gbp', 'quid',
    'yen', 'jpy', 'won', 'krw', 'yuan', 'rmb', 'cny', 'rupiah', 'idr', 'baht', 'thb', 'dong', 'vnd', 'sgd',
    'aud', 'cad', 'hkd', 'twd', 'myr', 'php', 'peso', 'pesos', 'ringgit', 'rupee', 'rupees', 'bucks',
  ]),
};

const ID: LangTable = {
  units: {
    nol: 0, kosong: 0, satu: 1, dua: 2, tiga: 3, empat: 4, lima: 5, enam: 6, tujuh: 7, delapan: 8,
    sembilan: 9, sepuluh: 10, sebelas: 11,
  },
  hundred: ['ratus', 'seratus'],
  scales: { ribu: 1_000, rb: 1_000, k: 1_000, juta: 1_000_000, jt: 1_000_000, miliar: 1_000_000_000, milyar: 1_000_000_000, m: 1_000_000_000 },
  fillers: new Set(['dan', 'lebih']),
  currency: new Set(['rupiah', 'rp', 'idr', 'perak']),
  special: 'id',
  slang: { seceng: 1_000, goceng: 5_000, noceng: 2_500, ceban: 10_000, goban: 50_000, cepek: 100_000 },
};

export type WordLang = 'en' | 'id' | 'fr' | 'de' | 'es' | 'pt' | 'it' | 'tr' | 'ru';
const TABLES: Record<WordLang, LangTable> = { en: EN, id: ID, fr: FR, de: DE, es: ES, pt: PT, it: IT, tr: TR, ru: RU };

const NUM_TOKEN = /^\d{1,3}(?:[.,]\d{3})+$|^\d+(?:[.,]\d+)?$/;
const ATTACHED = /^(\d+(?:[.,]\d+)?)(k|rb|jt|m|mil|b|million|juta|ribu|thousand)$/;

interface Tok {
  raw: string;
  f: string;
  idx: number;
}

const tokenize = (text: string, t?: LangTable): Tok[] => {
  const out: Tok[] = [];
  const norm = t?.norm ?? ((x: string) => fold(x).toLowerCase());
  const vocab = t?.split ? vocabOf(t) : null;
  (t?.prep ? t.prep(text) : text)
    .trim()
    .split(/\s+/)
    .filter(Boolean)
    .forEach((r, idx) => {
      const stripped = r.replace(/^[,;.!?"'()…$€£¥₩]+|[,;.!?"'()…]+$/g, '');
      const f = norm(stripped);
      const m = ATTACHED.exec(f);
      const parts = vocab && !m && f && !NUM_TOKEN.test(f) && !vocab.has(f) ? splitCompound(f, vocab) : null;
      if (parts) {
        parts.forEach((p) => out.push({ raw: r, f: p, idx }));
      } else if (m) {
        out.push({ raw: r, f: m[1], idx });
        out.push({ raw: r, f: m[2], idx });
      } else if (f) {
        out.push({ raw: r, f, idx });
      }
      // Ký hiệu tiền dính liền ("$20", "Rp50.000") -> coi như từ đơn vị đứng trước/sau
      if (/^[$€£¥₩]/.test(r) || /^rp/i.test(r)) out.push({ raw: r, f: 'usd', idx });
    });
  return out;
};

const numericOf = (f: string): number => {
  if (/^\d{1,3}(?:[.,]\d{3})+$/.test(f)) return Number(f.replace(/[.,]/g, ''));
  return Number(f.replace(',', '.'));
};

/** Đọc một cụm token số -> giá trị; ambiguous khi không chắc. */
function evalRun(run: Tok[], t: LangTable, opts: LatinOpts): { value: number; ambiguous: boolean } {
  let total = 0;
  let cur = 0; // phần trong nhóm hiện tại (chưa gặp đơn vị nghìn/triệu)
  let digit = 0; // số đang chờ ("two" trong "two hundred")
  let sawScale = false;
  let lastScale = 0;
  const flushGroup = (): number => {
    const g = cur + digit;
    cur = 0;
    digit = 0;
    return g;
  };
  for (const { f } of run) {
    if (NUM_TOKEN.test(f)) {
      digit += numericOf(f);
    } else if (t.slang && f in t.slang) {
      total += t.slang[f];
      sawScale = true;
    } else if (f in t.units) {
      digit += t.units[f];
    } else if (t.hundred.includes(f)) {
      if (f === 'seratus') cur += 100;
      else {
        cur += (digit || 1) * 100;
        digit = 0;
      }
    } else if (f in t.scales) {
      const g = flushGroup();
      total += (g || 1) * t.scales[f];
      lastScale = t.scales[f];
      sawScale = true;
    } else if (f === 'seribu' || f === 'sejuta' || f === 'semiliar') {
      const sc = f === 'seribu' ? 1_000 : f === 'sejuta' ? 1_000_000 : 1_000_000_000;
      total += flushGroup() * sc || sc;
      lastScale = sc;
      sawScale = true;
    } else if (f === 'puluh') {
      cur += (digit || 1) * 10;
      digit = 0;
    } else if (f === 'belas') {
      cur += 10 + digit;
      digit = 0;
    } else if (f === 'setengah' || f === 'half') {
      // "two million and a half" (sau đơn vị) hoặc "one and a half thousand" / "setengah juta" (trước đơn vị)
      if (lastScale > 0) total += lastScale / 2;
      else digit += 0.5;
    }
  }
  const rest = flushGroup();
  // "satu juta lima ratus" = 1,5 triệu: đuôi < 1000 sau đơn vị triệu trở lên nghĩa là nghìn.
  total += sawScale && rest > 0 && rest < 1000 && lastScale >= 1_000_000 ? rest * 1_000 : rest;
  if (!sawScale && total < 1000 && opts.bareThousands) {
    // VND/IDR: số trần 10..999 không đơn vị = nghìn; < 10 thì không đoán.
    return total >= 10 ? { value: total * 1000, ambiguous: false } : { value: total, ambiguous: total > 0 };
  }
  return { value: Math.round(total), ambiguous: false };
}

export function parseLatinAmount(text: string, lang: WordLang, opts: LatinOpts): AmountParse {
  const t = TABLES[lang];
  const toks = tokenize(text, t);
  const isNum = (f: string) =>
    NUM_TOKEN.test(f) || f in t.units || t.hundred.includes(f) || f in t.scales || (t.slang && f in t.slang) ||
    (t.special === 'id' && ['puluh', 'belas', 'seribu', 'sejuta', 'semiliar', 'setengah', 'seratus'].includes(f)) ||
    f === 'half';

  // Gom cụm token số liên tiếp (cho phép từ đệm "and"/"a"/"dan" ở giữa nếu sau nó vẫn là số)
  const runs: { toks: Tok[]; hasCurrency: boolean }[] = [];
  let cur: Tok[] = [];
  let pendingFiller = false;
  const close = (hasCur: boolean) => {
    if (cur.length) runs.push({ toks: cur, hasCurrency: hasCur });
    cur = [];
    pendingFiller = false;
  };
  for (let i = 0; i < toks.length; i++) {
    const f = toks[i].f;
    if (t.currency.has(f) || f === 'usd') {
      close(true);
      continue;
    }
    // "a hundred" / "a thousand": 'a' + hundred/scale = 1
    if (f === 'a' && lang === 'en') {
      const nx = toks[i + 1]?.f;
      if (nx && (t.hundred.includes(nx) || nx in t.scales)) {
        cur.push({ ...toks[i], f: 'one' });
        continue;
      }
      if (cur.length) pendingFiller = true;
      continue;
    }
    if (t.fillers.has(f)) {
      if (cur.length) pendingFiller = true;
      continue;
    }
    if (isNum(f)) {
      cur.push(toks[i]);
      pendingFiller = false;
    } else {
      close(false);
    }
  }
  close(false);
  void pendingFiller;

  // Một cụm chỉ gồm từ số đơn lẻ < 10 và không có đơn vị tiền không đủ bằng chứng (vd. "one of ...").
  const valid = runs
    .map((r) => ({ ...r, ev: evalRun(r.toks, t, opts) }))
    .filter((r) => {
      const hasDigitOrScale = r.toks.some((k) => NUM_TOKEN.test(k.f) || k.f in t.scales || (t.slang && k.f in t.slang) || t.hundred.includes(k.f));
      if (hasDigitOrScale || r.hasCurrency) return true;
      return r.ev.value >= 10; // "twenty", "fifty five"
    });
  if (valid.length === 0) return { amount: null, ambiguous: false, multiple: false, startToken: null };
  const last = valid[valid.length - 1];
  return {
    amount: last.ev.ambiguous || last.ev.value <= 0 ? null : last.ev.value,
    ambiguous: last.ev.ambiguous,
    multiple: valid.length > 1,
    startToken: last.toks[0].idx,
  };
}

/**
 * Ngôn ngữ chưa có bộ đọc riêng (đợt 2): chỉ đọc chữ số + hậu tố k/m ("20", "1.500", "2k", "1,5 m");
 * số bằng chữ do LLM đọc và luôn bị cross-check bằng bộ này.
 */
/** Chữ số Ả Rập (٠-٩) và Ba Tư (۰-۹) + dấu phân cách -> ASCII. */
const asciiDigits = (s: string): string =>
  s
    .replace(/[٠-٩]/g, (c) => String(c.charCodeAt(0) - 0x0660))
    .replace(/[۰-۹]/g, (c) => String(c.charCodeAt(0) - 0x06f0))
    .replace(/٬/g, ',')
    .replace(/٫/g, '.');

export function parseGenericAmount(text: string): AmountParse {
  const toks = tokenize(asciiDigits(text));
  const found: { v: number; idx: number }[] = [];
  for (let i = 0; i < toks.length; i++) {
    const f = toks[i].f;
    if (!NUM_TOKEN.test(f)) continue;
    let v = numericOf(f);
    const nx = toks[i + 1]?.f;
    if (nx === 'k') v *= 1_000;
    else if (nx === 'm' || nx === 'million' || nx === 'mil') v *= 1_000_000;
    else if (nx === 'b' || nx === 'billion') v *= 1_000_000_000;
    if (Number.isFinite(v) && v > 0) found.push({ v: Math.round(v), idx: toks[i].idx });
  }
  if (found.length === 0) return { amount: null, ambiguous: false, multiple: false, startToken: null };
  const last = found[found.length - 1];
  return { amount: last.v, ambiguous: false, multiple: found.length > 1, startToken: last.idx };
}
