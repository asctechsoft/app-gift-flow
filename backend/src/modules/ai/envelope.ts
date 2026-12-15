import { fold } from '../../common/text';

export interface EnvelopeName {
  name: string;
  confidence: number;
}

export interface EnvelopeResult {
  names: EnvelopeName[];
  best_name: string | null;
  relationship_guess: string | null;
  has_amount_text: boolean;
  /** Số tiền AI đọc được (chữ viết hoặc cộng các tờ tiền thấy rõ), null nếu không chắc. Chỉ để gợi ý, người dùng sửa được. */
  amount: number | null;
}

/** Dòng chúc/lời nhắn không phải tên người (so sánh sau khi bỏ dấu). */
const NOT_A_NAME =
  /^(mung|chuc|kinh mung|kinh chuc|tran trong|hanh phuc|tram nam|best wishes|happy|wedding|dam cuoi|co dau|chu re|tan hon|vu quy)\b/;

/** Lấy object JSON đầu tiên từ văn bản (có thể kèm ```json ... ``` hoặc chữ thừa). */
function extractJsonObject(raw: string | null | undefined): Record<string, any> | null {
  if (typeof raw !== 'string') return null;
  const text = raw.replace(/```[a-zA-Z]*/g, ' ');
  const start = text.indexOf('{');
  const end = text.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  try {
    const v = JSON.parse(text.slice(start, end + 1));
    return v && typeof v === 'object' && !Array.isArray(v) ? v : null;
  } catch {
    return null;
  }
}

/** Làm sạch tên người: bỏ dòng chúc/số điện thoại/số tiền; viết hoa chữ cái đầu mỗi từ, giữ dấu. */
export function cleanPersonName(input: string): string {
  let s = input.normalize('NFC').replace(/\s+/g, ' ').trim();
  s = s.replace(/^(từ|gửi|người gửi)\s*:\s*/i, '').trim();
  if (s.length < 2 || s.length > 60) return '';
  if (/\d/.test(s)) return ''; // số điện thoại / số tiền
  if (/[@#$%^&*_=+<>{}[\]\\|/]/.test(s)) return '';
  if (NOT_A_NAME.test(fold(s))) return '';
  if (['null', 'unknown', 'không rõ', 'khong ro', 'n/a'].includes(fold(s))) return '';
  if (!/\p{L}/u.test(s)) return '';
  return s
    .toLocaleLowerCase('vi')
    .split(' ')
    .map((w) => (w ? w.charAt(0).toLocaleUpperCase('vi') + w.slice(1) : w))
    .join(' ');
}

/** Parse phòng thủ đầu ra model: bỏ code fence, chịu chữ thừa; sai định dạng -> kết quả rỗng (không ném lỗi). */
export function parseEnvelopeOutput(raw: string | null | undefined): EnvelopeResult {
  const empty: EnvelopeResult = { names: [], best_name: null, relationship_guess: null, has_amount_text: false, amount: null };
  const obj = extractJsonObject(raw);
  if (!obj) return empty;

  const rawNames: unknown[] = Array.isArray(obj.names) ? obj.names : [];
  if (!rawNames.length && typeof obj.best_name === 'string') rawNames.push(obj.best_name);

  const seen = new Set<string>();
  const cands: Array<EnvelopeName & { i: number }> = [];
  rawNames.forEach((n, i) => {
    const rawName = typeof n === 'string' ? n : typeof (n as any)?.name === 'string' ? (n as any).name : '';
    const name = cleanPersonName(rawName);
    if (!name) return;
    const key = fold(name);
    if (seen.has(key)) return;
    seen.add(key);
    const c = typeof n === 'object' && n !== null ? Number((n as any).confidence) : NaN;
    const confidence = Number.isFinite(c) ? Math.min(1, Math.max(0, Math.round(c * 100) / 100)) : 0.5;
    cands.push({ name, confidence, i });
  });
  cands.sort((a, b) => b.confidence - a.confidence || a.i - b.i);
  const names = cands.slice(0, 3).map(({ name, confidence }) => ({ name, confidence }));

  let rel: string | null = null;
  if (typeof obj.relationship_guess === 'string') {
    const r = obj.relationship_guess.replace(/\s+/g, ' ').trim().toLowerCase();
    if (r && r.length <= 40 && !['null', 'none', 'không rõ', 'khong ro', 'unknown'].includes(fold(r))) rel = r;
  }
  const a = typeof obj.amount === 'string' ? Number(obj.amount.replace(/[.,\s]/g, '')) : Number(obj.amount);
  const amount = Number.isFinite(a) && a > 0 && a <= 1_000_000_000_000 ? Math.round(a) : null;
  return {
    names,
    best_name: names[0]?.name ?? null,
    relationship_guess: rel,
    has_amount_text: obj.has_amount_text === true || amount !== null,
    amount,
  };
}

export interface NormalizedImage {
  base64: string;
  bytes: number;
}

/**
 * Chuẩn hoá base64 ảnh: bỏ tiền tố `data:...;base64,` và khoảng trắng, kiểm tra ký tự hợp lệ,
 * trả về kích thước sau giải mã. Ném Error('empty'|'invalid') khi sai; kiểm tra trần kích thước ở tầng gọi.
 */
export function normalizeImageBase64(input: string): NormalizedImage {
  let s = input.trim().replace(/^data:[^,]*,/i, '').replace(/\s+/g, '');
  if (!s) throw new Error('empty');
  if (!/^[A-Za-z0-9+/]+={0,2}$/.test(s) || s.length % 4 === 1) throw new Error('invalid');
  const pad = s.endsWith('==') ? 2 : s.endsWith('=') ? 1 : 0;
  const bytes = Math.floor((s.length * 3) / 4) - pad;
  if (bytes <= 0) throw new Error('empty');
  return { base64: s, bytes };
}
