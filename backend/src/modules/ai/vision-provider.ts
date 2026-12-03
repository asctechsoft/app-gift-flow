import { AppConfig } from '../../config/config';
import { callWithRetry } from './providers';
import { ProviderError, VisionProvider } from './ai.types';

export const ENVELOPE_PROMPT = `Bạn đọc ẢNH một phong bì mừng cưới tại Việt Nam. Chỉ làm một việc: tìm TÊN NGƯỜI TẶNG (người gửi phong bì).
Trả về JSON nghiêm ngặt (strict JSON), không giải thích, không markdown, đúng dạng:
{"names":[{"name":string,"confidence":number}],"relationship_guess":string|null,"has_amount_text":boolean}
Quy tắc:
- names: tối đa 3 tên ứng viên của NGƯỜI ĐANG TẶNG (chỉ tên người GỬI), tốt nhất đứng đầu; confidence từ 0 đến 1. Tên thường nằm sau "Từ", "Gửi", "Người gửi" hoặc là tên viết tay trên phong bì.
- Giữ nguyên dấu tiếng Việt. Không lấy tên cô dâu/chú rể/người nhận, lời chúc ("Mừng hạnh phúc", "Trăm năm hạnh phúc"), số điện thoại, địa chỉ hay số tiền.
- KHÔNG ĐƯỢC bịa tên (never invent a name). Nếu không đọc được hoặc không chắc: names là mảng rỗng (null thay vì đoán).
- relationship_guess: quan hệ ngắn tiếng Việt (bạn, đồng nghiệp, họ hàng, ...) CHỈ khi phong bì ghi rõ; nếu không thì null.
- has_amount_text: true nếu thấy có ghi số tiền trên phong bì. KHÔNG trả về số tiền.`;

/** Vision qua chat completions tương thích OpenAI: ảnh gửi dạng image_url data URI. Không log ảnh/base64. */
export class OpenAiVisionProvider implements VisionProvider {
  readonly name = 'openai-vision';
  constructor(private readonly cfg: AppConfig) {}

  async readEnvelope(imageBase64: string, mime: string): Promise<string> {
    const res = await callWithRetry(this.cfg, 'vision', (signal) =>
      fetch(`${this.cfg.openaiBaseUrl}/chat/completions`, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${this.cfg.openaiApiKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          model: this.cfg.visionModel,
          temperature: 0,
          max_tokens: 300,
          messages: [
            { role: 'system', content: ENVELOPE_PROMPT },
            {
              role: 'user',
              content: [
                { type: 'text', text: 'Đọc tên người tặng trên phong bì này. Chỉ trả JSON.' },
                { type: 'image_url', image_url: { url: `data:${mime};base64,${imageBase64}`, detail: 'high' } },
              ],
            },
          ],
        }),
        signal,
      }),
    );
    const json = (await res.json()) as { choices?: Array<{ message?: { content?: string } }> };
    const content = json.choices?.[0]?.message?.content;
    if (!content) throw new ProviderError('vision empty response', true);
    return content;
  }
}

/**
 * Vision mock (dev/test): nếu ảnh giải mã ra văn bản JSON thì trả nguyên văn đó (để test dựng đầu ra model);
 * ngược lại coi như không đọc được.
 */
export class MockVisionProvider implements VisionProvider {
  readonly name = 'mock-vision';
  async readEnvelope(imageBase64: string): Promise<string> {
    const text = Buffer.from(imageBase64, 'base64').toString('utf8').trim();
    return text.startsWith('{') || text.startsWith('`')
      ? text
      : '{"names":[],"relationship_guess":null,"has_amount_text":false}';
  }
}
