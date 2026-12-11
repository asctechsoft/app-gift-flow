import type { AmountParse } from '../vn-amount';

/**
 * Bộ đọc số tiền cho tiếng Hàn / Nhật / Trung (hệ đếm theo vạn: 十 百 千 万 億). F-17.
 * Thuật toán chung: ghép các chữ số + đơn vị liên tiếp thành một cụm rồi tính theo nhóm 万/億.
 */
export interface CjkSpec {
  digits: Record<string, number>;
  /** 十/百/千 (nhỏ hơn một vạn). */
  small: Record<string, number>;
  /** 万/億... (bội số của nhóm). */
  big: Record<string, number>;
  /** Từ đơn vị tiền ngay sau số (làm bằng chứng đây là số tiền). */
  currencyWords: string[];
  /** Cho phép viết tắt "一万五" = 15000, "一千二" = 1200 (tiếng Trung). */
  trailingDigitAbbrev: boolean;
}

const ARABIC = /[0-9０-９]/;

const toAscii = (s: string): string => s.replace(/[０-９]/g, (c) => String(c.charCodeAt(0) - 0xff10));

/** Một ký tự có thể nằm trong cụm số. */
const isNumChar = (ch: string, spec: CjkSpec): boolean =>
  ARABIC.test(ch) || ch === ',' || ch === '.' || ch in spec.digits || ch in spec.small || ch in spec.big;

interface Seg {
  text: string;
  start: number;
  end: number;
  followedByCurrency: boolean;
}

function findSegments(text: string, spec: CjkSpec): Seg[] {
  const segs: Seg[] = [];
  const chars = Array.from(text);
  let i = 0;
  // Vị trí theo ký tự (code point) để cắt currencyWords chính xác.
  while (i < chars.length) {
    const ch = chars[i];
    // Dấu , . chỉ thuộc cụm khi nằm giữa hai chữ số ("30,000").
    const startsNum = ARABIC.test(ch) || ch in spec.digits || ch in spec.small || ch in spec.big;
    if (!startsNum) {
      i++;
      continue;
    }
    let j = i;
    while (j < chars.length) {
      const c = chars[j];
      if (c === ',' || c === '.') {
        if (j + 1 < chars.length && ARABIC.test(chars[j + 1]) && j > i && ARABIC.test(chars[j - 1])) {
          j++;
          continue;
        }
        break;
      }
      if (c === ' ' && j + 1 < chars.length && isNumChar(chars[j + 1], spec) && j > i) {
        // khoảng trắng giữa hai phần của cùng một số ("3 万 5 千", "삼 만")
        j++;
        continue;
      }
      if (!isNumChar(c, spec)) break;
      j++;
    }
    let seg = chars.slice(i, j).join('').trim();
    const rest = chars.slice(j).join('').trimStart();
    const followedByCurrency = spec.currencyWords.some((w) => rest.toLowerCase().startsWith(w));
    if (seg) segs.push({ text: seg, start: i, end: j, followedByCurrency });
    i = j === i ? i + 1 : j;
    seg = '';
  }
  return segs;
}

function evalSegment(raw: string, spec: CjkSpec): { value: number; ambiguous: boolean } {
  const text = toAscii(raw).replace(/\s+/g, '');
  let total = 0; // các nhóm vạn đã chốt
  let sec = 0; // nhóm hiện tại (dưới một vạn)
  let num = 0; // chữ số đang chờ
  let lastWasDigitAfterUnit: number | null = null; // để xử lý viết tắt 一万五
  let lastUnitVal = 0;
  const chars = Array.from(text);
  let i = 0;
  let hadUnit = false;
  while (i < chars.length) {
    const ch = chars[i];
    if (ARABIC.test(ch)) {
      let j = i;
      while (j < chars.length && (ARABIC.test(chars[j]) || ((chars[j] === ',' || chars[j] === '.') && ARABIC.test(chars[j + 1] ?? '')))) j++;
      const token = chars.slice(i, j).join('');
      const v = /^\d{1,3}(,\d{3})+$/.test(token) ? Number(token.replace(/,/g, '')) : Number(token.replace(/,/g, '.'));
      num = Number.isFinite(v) ? v : 0;
      lastWasDigitAfterUnit = lastUnitVal > 0 ? num : null;
      i = j;
      continue;
    }
    if (ch in spec.digits) {
      num = spec.digits[ch];
      lastWasDigitAfterUnit = lastUnitVal > 0 ? num : null;
    } else if (ch in spec.small) {
      sec += (num || 1) * spec.small[ch];
      num = 0;
      lastUnitVal = spec.small[ch];
      lastWasDigitAfterUnit = null;
      hadUnit = true;
    } else if (ch in spec.big) {
      sec += num;
      total += (sec || 1) * spec.big[ch];
      sec = 0;
      num = 0;
      lastUnitVal = spec.big[ch];
      lastWasDigitAfterUnit = null;
      hadUnit = true;
    }
    i++;
  }
  if (spec.trailingDigitAbbrev && lastWasDigitAfterUnit !== null && num === lastWasDigitAfterUnit && lastUnitVal >= 100 && num < 10) {
    // "一万五" = 15000, "一千二" = 1200, "三百五" = 350
    total += sec + (num * lastUnitVal) / 10;
  } else {
    total += sec + num;
  }
  void hadUnit;
  return { value: Math.round(total), ambiguous: false };
}

/** Một cụm có đủ bằng chứng là số tiền không (tránh nhầm họ tên: 이 / 三浦 / 万里). */
function isMoneySegment(seg: Seg, spec: CjkSpec): boolean {
  const t = seg.text;
  const hasArabic = ARABIC.test(t);
  if (seg.followedByCurrency) return true;
  if (hasArabic) return true;
  const hasDigit = Array.from(t).some((c) => c in spec.digits);
  const hasUnit = Array.from(t).some((c) => c in spec.small || c in spec.big);
  return hasDigit && hasUnit;
}

export function parseCjkAmount(text: string, spec: CjkSpec): AmountParse {
  const segs = findSegments(text, spec).filter((s) => isMoneySegment(s, spec));
  if (segs.length === 0) return { amount: null, ambiguous: false, multiple: false, startToken: null };
  const last = segs[segs.length - 1];
  const { value } = evalSegment(last.text, spec);
  return {
    amount: value > 0 ? value : null,
    ambiguous: false,
    multiple: segs.length > 1,
    startToken: last.start,
  };
}

export const KO_SPEC: CjkSpec = {
  digits: { 영: 0, 공: 0, 일: 1, 이: 2, 삼: 3, 사: 4, 오: 5, 육: 6, 칠: 7, 팔: 8, 구: 9 },
  small: { 십: 10, 백: 100, 천: 1000 },
  big: { 만: 10_000, 억: 100_000_000, 조: 1_000_000_000_000 },
  currencyWords: ['원', '달러', '불', '유로', '엔', '위안', 'won', 'krw'],
  trailingDigitAbbrev: false,
};

export const JA_SPEC: CjkSpec = {
  digits: { 〇: 0, 零: 0, 一: 1, 二: 2, 三: 3, 四: 4, 五: 5, 六: 6, 七: 7, 八: 8, 九: 9 },
  small: { 十: 10, 百: 100, 千: 1000, 拾: 10 },
  big: { 万: 10_000, 億: 100_000_000, 兆: 1_000_000_000_000 },
  currencyWords: ['円', 'えん', 'エン', 'ドル', 'ユーロ', '元', 'yen', 'jpy'],
  trailingDigitAbbrev: false,
};

export const ZH_SPEC: CjkSpec = {
  digits: {
    零: 0, 〇: 0, 一: 1, 二: 2, 两: 2, 兩: 2, 三: 3, 四: 4, 五: 5, 六: 6, 七: 7, 八: 8, 九: 9,
    壹: 1, 贰: 2, 貳: 2, 叁: 3, 參: 3, 肆: 4, 伍: 5, 陆: 6, 陸: 6, 柒: 7, 捌: 8, 玖: 9,
  },
  small: { 十: 10, 百: 100, 千: 1000, 拾: 10, 佰: 100, 仟: 1000 },
  big: { 万: 10_000, 萬: 10_000, 亿: 100_000_000, 億: 100_000_000 },
  currencyWords: ['元', '块', '塊', '圆', '圓', '人民币', '人民幣', '新台币', '新台幣', '港币', '港幣', '美元', '欧元', '歐元', '日元', 'rmb', 'cny'],
  trailingDigitAbbrev: true,
};
