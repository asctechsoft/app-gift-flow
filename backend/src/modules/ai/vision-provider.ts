import { AppConfig } from '../../config/config';
import { callWithRetry } from './providers';
import { ProviderError, VisionProvider } from './ai.types';

export const ENVELOPE_PROMPT = `Photo of a Vietnamese wedding gift envelope/note (print or HANDWRITING, maybe tilted, banknotes may be beside it). Find the GIVER's name and the amount.
Output strict JSON only, no prose/markdown:
{"names":[{"name":string,"confidence":0-1}],"relationship_guess":string|null,"has_amount_text":boolean,"amount":integer|null}
Read all text first. Giver = after "Người gửi/Từ/Gửi" or the handwritten sender line; NOT the recipient ("Người nhận/Kính gửi/Chú.../Cô...").
names: max 3, best first. Keep the writer's wording incl. kinship words ("Con bác Hằng", "Cô Lan", "Gia đình chú Tư"), keep Vietnamese diacritics; if handwriting is ambiguous give the most plausible Vietnamese reading first, other reading lower confidence. Exclude bride/groom/recipient, blessings ("Mừng hạnh phúc"), phone numbers, addresses (xóm, thôn, quận), amounts. Never invent: unreadable -> [].
relationship_guess: short Vietnamese (bạn, đồng nghiệp, họ hàng...) ONLY if written, else null.
amount: whole number, in the written currency (default VND): "500k"/"500 nghìn"=500000, "1tr"=1000000, "2.000.000"=2000000. The photo may hold BOTH paper with writing and loose banknotes: names come only from the paper, amount from the paper or the notes. Read each note's printed denomination number (VND colors: 10.000 brown-yellow, 20.000 blue, 50.000 pink, 100.000 green, 200.000 red-brown, 500.000 cyan). Prefer written amount; else sum the clearly visible banknotes' denominations (1x100.000+2x50.000=200000), skipping covered/unclear notes. Unsure or none -> null.
has_amount_text: true if an amount is written on the paper.`;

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
          max_tokens: 250,
          messages: [
            { role: 'system', content: ENVELOPE_PROMPT },
            {
              role: 'user',
              content: [
                { type: 'text', text: 'Return the JSON.' },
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
      : '{"names":[],"relationship_guess":null,"has_amount_text":false,"amount":null}';
  }
}
