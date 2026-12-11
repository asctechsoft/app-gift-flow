import { Logger } from '@nestjs/common';
import { AppConfig } from '../../config/config';
import { SUPPORTED_CURRENCIES, normalizeCurrency } from '../../common/currency';
import { AmountCtx, langOf } from './amount';
import { Candidate, ExtractionProvider, ProviderError, SttProvider, SttResult } from './ai.types';

/** fetch có timeout + retry giới hạn (chỉ với lỗi tạm thời: mạng/429/5xx). */
export async function callWithRetry(
  cfg: AppConfig,
  label: string,
  doFetch: (signal: AbortSignal) => Promise<Response>,
): Promise<Response> {
  const log = new Logger('AiProvider');
  let lastErr: unknown;
  for (let attempt = 0; attempt <= cfg.aiMaxRetries; attempt++) {
    const ctl = new AbortController();
    const timer = setTimeout(() => ctl.abort(), cfg.aiTimeoutMs);
    try {
      const res = await doFetch(ctl.signal);
      if (res.ok) return res;
      const retryable = res.status === 429 || res.status >= 500;
      // Không bao giờ log body (có thể chứa nội dung/PII) hay header Authorization.
      log.warn(`${label} HTTP ${res.status} (attempt ${attempt + 1})`);
      lastErr = new ProviderError(`${label} HTTP ${res.status}`, retryable);
      if (!retryable) break;
    } catch (e) {
      log.warn(`${label} network/timeout (attempt ${attempt + 1})`);
      lastErr = new ProviderError(`${label} ${(e as Error).name}`, true);
    } finally {
      clearTimeout(timer);
    }
  }
  throw lastErr instanceof ProviderError ? lastErr : new ProviderError(`${label} failed`);
}

/** STT thật qua API tương thích OpenAI. Tên model lấy từ cấu hình, không hardcode. */
export class OpenAiSttProvider implements SttProvider {
  readonly name = 'openai-stt';
  constructor(private readonly cfg: AppConfig) {}

  async transcribe(audio: Buffer, mime: string): Promise<SttResult> {
    const ext = mime.includes('wav') ? 'wav' : mime.includes('ogg') ? 'ogg' : mime.includes('webm') ? 'webm' : 'm4a';
    const res = await callWithRetry(this.cfg, 'stt', (signal) => {
      const form = new FormData();
      form.append('file', new Blob([new Uint8Array(audio)], { type: mime }), `segment.${ext}`);
      form.append('model', this.cfg.sttModel);
      form.append('language', 'vi');
      form.append('response_format', 'json');
      // gợi ý ngữ cảnh giúp nhận đúng "triệu/nghìn/rưỡi" và tên riêng
      form.append('prompt', 'Ghi nhận tiền mừng cưới: tên khách, quan hệ, số tiền đồng. Ví dụ: Anh Hùng bạn bố mừng hai triệu rưỡi.');
      return fetch(`${this.cfg.openaiBaseUrl}/audio/transcriptions`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${this.cfg.openaiApiKey}` },
        body: form,
        signal,
      });
    });
    const json = (await res.json()) as { text?: string };
    return { transcript: (json.text ?? '').trim() };
  }
}

const EXTRACTION_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  required: ['guest_name', 'relationship_label', 'amount_vnd', 'currency', 'needs_review', 'warnings'],
  properties: {
    guest_name: { type: ['string', 'null'] },
    relationship_label: { type: ['string', 'null'] },
    amount_vnd: { type: ['integer', 'null'] },
    currency: { type: 'string', enum: [...SUPPORTED_CURRENCIES] },
    needs_review: { type: 'boolean' },
    warnings: { type: 'array', items: { type: 'string' } },
  },
};

const SYSTEM_PROMPT = `Bạn trích xuất dữ liệu tiền mừng cưới từ MỘT lượt nói tiếng Việt (một phong bì).
Chỉ trả JSON đúng schema. Quy tắc:
- guest_name: tên khách đúng như người nói, kể cả xưng hô đứng đầu ("Anh Long"); không bịa; không có tên thì null.
- relationship_label: chỉ khi người nói nêu rõ (vd "bạn bố", "bên ngoại", "đồng nghiệp"); không suy đoán, thiếu thì null.
- amount_vnd: số nguyên VND. "hai triệu rưỡi"=2500000, "một triệu hai"=1200000, "500k"=500000.
- Tiền mặc định là VND. Số trần 10..999 KHÔNG nêu đơn vị = nghìn đồng: "500"/"năm trăm"=500000, "20"/"hai mươi"=20000, "200"=200000. Các từ "đồng", "đ" ngay sau số chỉ là đơn vị VND, bỏ qua. "đô"/"đô la" sau số nhỏ (<= 50.000) là đô la Mỹ (xem luật currency_mismatch); "đô" sau số hàng triệu thì là đồng.
- Số trần < 10 không nêu đơn vị (vd "mừng 2", "năm"): amount_vnd=null, needs_review=true, warnings gồm "amount_ambiguous".
- Nếu người nói tự sửa ("hai triệu à nhầm ba triệu"): lấy số cuối, needs_review=true, warnings gồm "self_correction".
- Thiếu tên: warnings gồm "name_missing", needs_review=true. Thiếu tiền: "amount_missing", needs_review=true.
- Nếu không phải lời đọc tiền mừng (ồn, người khác nói): tất cả null, needs_review=true, warnings ["no_content"].
- Ngữ cảnh: người ghi đang đọc to từng phong bì tiền mừng cưới. Lời nói thường ngắn, dạng "<xưng hô> <tên> <quan hệ> <số tiền>" nhưng thứ tự có thể đảo; bỏ qua từ đệm (ờ, à, ừm, mừng, bao, phong bì, cho, nhé, dạ).
- Số tiền tiếng Việt: "một triệu hai"=1200000, "hai chục"=20000 chỉ khi nói rõ nghìn ("hai chục nghìn"); "năm trăm"/"năm trăm nghìn"/"500k"/"500 ngàn"=500000; "một triệu rưỡi"=1500000; "hai triệu năm"=2500000; chữ số viết liền ("2tr", "2 triệu") cũng hợp lệ. Mọi số quy về VND nguyên.
- guest_name: GIỮ NGUYÊN xưng hô như người nói ("Anh Long", "Chị Mai", "Bác Tư", "Ông Tuấn"), giữ dấu tiếng Việt, viết hoa chữ cái đầu mỗi từ. Không bỏ xưng hô, không tự đổi hay "sửa" tên.
- relationship_label: dạng ngắn gọn, viết thường (ví dụ "bạn bố", "bạn mẹ", "họ hàng", "đồng nghiệp", "bạn thân", "hàng xóm", "bên ngoại", "bên nội"). Không suy đoán từ xưng hô.
- Nếu lượt nói chứa NHIỀU người hoặc NHIỀU số tiền khác nhau: chỉ lấy người/số tiền đầu tiên và thêm warnings "multiple_entries", needs_review=true.
- Tiếng lóng: "củ" = triệu ("hai củ"=2000000, "hai củ rưỡi"=2500000). Chỉ hiểu vậy khi đứng ngay sau số; "cụ" (người lớn tuổi) không phải đơn vị tiền.
- Tiền của sự kiện luôn là VND. Nếu người nói nêu RÕ đơn vị tiền khác VND ("đô la", "dollar", "euro", "yên", "won", "nhân dân tệ"...): GIỮ NGUYÊN con số người nói (không quy đổi tỷ giá, không nhân nghìn; "hai mươi đô la" = 20), thêm warnings "currency_mismatch", needs_review=true. "đô" đứng một mình sau số nhỏ (vd "100 đô") cũng là đô la Mỹ: giữ số 100 và thêm currency_mismatch; sau số hàng triệu thì là đồng.
- Người nói có thể dùng ngôn ngữ khác tiếng Việt (vd tiếng Anh "twenty dollars", tiếng Hàn "삼만 원"): vẫn đọc số theo đúng ngôn ngữ thực sự được nói, đổi ra chữ số nguyên.
- Không bao giờ bịa tên hoặc số tiền không có trong lời nói.
- Văn bản đến từ nhận dạng giọng nói nên có thể sai chính tả: không sửa tên thành tên "đúng hơn" khi không có bằng chứng; nếu tên nghe vô nghĩa hoặc không chắc thì vẫn giữ nguyên chữ nghe được và thêm warnings "name_uncertain", needs_review=true.
- needs_review chỉ được true khi warnings có ÍT NHẤT MỘT mã cảnh báo; tên + số tiền rõ ràng (kể cả "20k", "hai mươi", "500") thì needs_review=false, warnings=[].
Không giải thích, không thêm trường.`;

const LANG_NAMES: Record<string, string> = {
  vi: 'Vietnamese',
  en: 'English',
  ko: 'Korean',
  ja: 'Japanese',
  zh: 'Chinese',
  id: 'Indonesian',
  other: "the speaker's language",
};

/** Prompt theo ngôn ngữ + tiền tệ sự kiện. vi+VND giữ nguyên prompt cũ đã tinh chỉnh (BR-48, AC8). */
export function systemPromptFor(ctx: AmountCtx = {}): string {
  const currency = normalizeCurrency(ctx.currency);
  const lang = langOf(ctx.locale);
  if (lang === 'vi' && currency === 'VND') return SYSTEM_PROMPT;
  const bare = currency === 'VND' || currency === 'IDR';
  const bareRule = bare
    ? '- A bare number 10..999 with no unit means thousands (500 = 500000).'
    : '- A bare number is the exact amount in units (20 = 20). Never multiply by 1000 unless a thousand-unit is spoken.';
  return `You extract gift-money data from ONE spoken utterance (one envelope) at a wedding/party. The utterance is in ${LANG_NAMES[lang]}. Return JSON matching the schema only.
Rules:
- guest_name: the guest's name exactly as spoken (keep honorifics/titles, original script); never invent; null if absent.
- relationship_label: only if explicitly stated, short and lowercase; otherwise null.
- currency: always "${currency}" (the event's currency). Do NOT convert between currencies.
- amount_vnd (legacy field name): integer amount in WHOLE units of ${currency}, no decimals/cents. Convert spoken numbers to digits ("twenty dollars"=20, "삼만 원"=30000, "三万円"=30000, "五十块"=50, "lima puluh ribu"=50000).
${bareRule}
- Bare number < 10 with no unit and no currency word: amount_vnd=null, needs_review=true, warnings include "amount_ambiguous".
- If the speaker corrects themselves, take the last amount, needs_review=true, warnings include "self_correction".
- Missing name: "name_missing"; missing amount: "amount_missing" (needs_review=true).
- The speaker may actually use a different language than expected: read the numbers in the language really spoken and still output integer digits.
- Not a gift utterance: all null, needs_review=true, warnings ["no_content"].
- Several people/amounts: take the first, warnings include "multiple_entries", needs_review=true.
- If the speaker names a different currency than ${currency}, keep the spoken number and add warning "currency_mismatch", needs_review=true.
- needs_review may be true only with at least one warning code. Clear name + amount => needs_review=false, warnings=[].
No explanations, no extra fields.`;
}

export class OpenAiExtractionProvider implements ExtractionProvider {
  readonly name = 'openai-llm';
  constructor(private readonly cfg: AppConfig) {}

  async extract(transcript: string, ctx: AmountCtx = {}): Promise<Candidate> {
    const res = await callWithRetry(this.cfg, 'llm', (signal) =>
      fetch(`${this.cfg.openaiBaseUrl}/chat/completions`, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${this.cfg.openaiApiKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          model: this.cfg.llmModel,
          temperature: 0,
          messages: [
            { role: 'system', content: systemPromptFor(ctx) },
            { role: 'user', content: transcript },
          ],
          response_format: {
            type: 'json_schema',
            json_schema: { name: 'gift_envelope', strict: true, schema: EXTRACTION_SCHEMA },
          },
        }),
        signal,
      }),
    );
    const json = (await res.json()) as { choices?: Array<{ message?: { content?: string } }> };
    const content = json.choices?.[0]?.message?.content;
    if (!content) throw new ProviderError('llm empty response', true);
    try {
      return JSON.parse(content) as Candidate;
    } catch {
      throw new ProviderError('llm invalid json', true);
    }
  }
}

/** Câu mẫu cho STT mock: chạy được toàn bộ luồng khi chưa có API key. Chỉ dùng dev. */
const MOCK_SAMPLES = [
  'Anh Nguyễn Văn Hùng, bạn bố, hai triệu',
  'Cô Hoa bên ngoại năm trăm nghìn',
  'Anh Thành mừng một triệu rưỡi',
  'Bác Tư năm trăm',
  'Chị Lan đồng nghiệp một triệu',
  'Em Đức bạn thân hai triệu',
  'Anh Hùng hai triệu à nhầm ba triệu',
  'Anh Nguyễn Văn Hùng, bạn bố, hai triệu',
];

export class MockSttProvider implements SttProvider {
  readonly name = 'mock-stt';
  private i = 0;

  async transcribe(_audio: Buffer, _mime: string, hint?: string): Promise<SttResult> {
    if (hint && hint.trim()) return { transcript: hint.trim() };
    const t = MOCK_SAMPLES[this.i % MOCK_SAMPLES.length];
    this.i++;
    return { transcript: t };
  }
}
