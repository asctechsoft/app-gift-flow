import { loadConfig } from '../../config/config';
import { AiService } from './ai.service';
import { MockSttProvider } from './providers';
import { EnvelopeService } from '../ai-parse/envelope.service';
import { normalizeImageBase64, parseEnvelopeOutput } from './envelope';
import { MockVisionProvider } from './vision-provider';
import { RuleExtractionProvider } from './rule-extraction';

const cfg = loadConfig({
  JWT_ACCESS_SECRET: 'x'.repeat(40),
  AI_PROVIDER: 'mock',
  DB_TYPE: 'sqljs',
} as NodeJS.ProcessEnv);

const ai = new AiService(new MockSttProvider(), new RuleExtractionProvider(), cfg, new MockVisionProvider());
const run = (hint: string) => ai.process(Buffer.alloc(16), 'audio/mp4', hint);

describe('AI pipeline (bộ câu bắt buộc trong blueprint)', () => {
  it('Anh Nguyễn Văn Hùng, bạn bố, hai triệu', async () => {
    const r = await run('Anh Nguyễn Văn Hùng, bạn bố, hai triệu.');
    expect(r.candidate).toMatchObject({
      guest_name: 'Nguyễn Văn Hùng',
      relationship_label: 'Bạn bố',
      amount_vnd: 2_000_000,
      needs_review: false,
    });
  });

  it('Cô Hoa bên ngoại năm trăm nghìn', async () => {
    const r = await run('Cô Hoa bên ngoại năm trăm nghìn');
    expect(r.candidate).toMatchObject({
      guest_name: 'Cô Hoa',
      relationship_label: 'Bên ngoại',
      amount_vnd: 500_000,
      needs_review: false,
    });
  });

  it('Anh Thành mừng một triệu rưỡi', async () => {
    const r = await run('Anh Thành mừng một triệu rưỡi');
    expect(r.candidate.amount_vnd).toBe(1_500_000);
    expect(r.candidate.guest_name).toBe('Anh Thành');
    expect(r.candidate.needs_review).toBe(false);
  });

  it('Bác Tư năm trăm -> mặc định VND: 500.000đ, không cần duyệt', async () => {
    const r = await run('Bác Tư năm trăm');
    expect(r.candidate.amount_vnd).toBe(500_000);
    expect(r.candidate.warnings).not.toContain('amount_ambiguous');
  });

  it('số trần < 10 vẫn không đoán -> cần duyệt', async () => {
    const r = await run('Bác Tư mừng 2');
    expect(r.candidate.amount_vnd).toBeNull();
    expect(r.candidate.needs_review).toBe(true);
    expect(r.candidate.warnings).toContain('amount_ambiguous');
  });

  it('nói sửa lại: không ghi hai khoản, buộc duyệt', async () => {
    const r = await run('Anh Hùng hai triệu à nhầm ba triệu');
    expect(r.candidate.amount_vnd).toBe(3_000_000);
    expect(r.candidate.needs_review).toBe(true);
    expect(r.candidate.warnings).toContain('self_correction');
  });

  it('thiếu tên -> pending_review (BR05/BR14)', async () => {
    const r = await run('hai triệu');
    expect(r.candidate.guest_name).toBeNull();
    expect(r.candidate.needs_review).toBe(true);
    expect(r.candidate.warnings).toContain('name_missing');
  });

  it('âm thanh yên lặng/ồn -> no_content, không bịa bản ghi', async () => {
    const r = await run(' ');
    // hint rỗng -> mock dùng câu mẫu; kiểm tra nhánh transcript quá ngắn trực tiếp:
    const empty = await new AiService(
      { name: 'x', transcribe: async () => ({ transcript: '...' }) },
      new RuleExtractionProvider(),
      cfg,
      new MockVisionProvider(),
    ).process(Buffer.alloc(16), 'audio/mp4');
    expect(empty.candidate.warnings).toContain('no_content');
    expect(r.candidate).toBeDefined();
  });

  it('LLM trả số khác luật xác định -> dùng luật + buộc duyệt', () => {
    const c = ai.normalize(
      { guest_name: 'Hùng', amount_vnd: 200_000, needs_review: false, warnings: [] },
      'Anh Hùng hai triệu',
    );
    expect(c.amount_vnd).toBe(2_000_000);
    expect(c.warnings).toContain('amount_mismatch');
    expect(c.needs_review).toBe(true);
  });

  it('chặn số tiền vượt trần', () => {
    const c = ai.normalize({ guest_name: 'Hùng', amount_vnd: 5_000_000_000 }, 'Anh Hùng năm tỷ');
    expect(c.amount_vnd).toBeNull();
    expect(c.warnings).toContain('amount_out_of_range');
  });

  describe('LLM tự đánh dấu needs_review không nêu lý do', () => {
    it('bằng chứng xác định đủ mạnh (số tiền khớp + tên có trong câu) -> không bắt duyệt', () => {
      const c = ai.normalize({ guest_name: 'Anh Hùng', amount_vnd: 20_000, needs_review: true, warnings: [] }, 'anh Hùng 20k');
      expect(c.amount_vnd).toBe(20_000);
      expect(c.needs_review).toBe(false);
    });
    it('tên không xuất hiện trong câu nói -> vẫn bắt duyệt (không tin tên do LLM tự nghĩ ra)', () => {
      const c = ai.normalize({ guest_name: 'Anh Quân', amount_vnd: 20_000, needs_review: true, warnings: [] }, 'anh Hùng 20k');
      expect(c.needs_review).toBe(true);
      expect(c.warnings).toContain('model_unsure');
    });
    it('số tiền LLM khác bộ đọc số -> vẫn bắt duyệt', () => {
      const c = ai.normalize({ guest_name: 'Anh Hùng', amount_vnd: 2_000_000, needs_review: true, warnings: [] }, 'anh Hùng 20k');
      expect(c.needs_review).toBe(true);
    });
  });

  it('cảnh báo name_missing/amount_missing của LLM bị bỏ khi kết quả đã có tên + số tiền', () => {
    const c = ai.normalize(
      { guest_name: 'Chị Mai', amount_vnd: 500_000, needs_review: true, warnings: ['name_missing', 'amount_missing'] },
      'Chị Mai năm trăm',
    );
    expect(c.warnings).toEqual([]);
    expect(c.needs_review).toBe(false);
  });

  it('thiếu tên thật sự vẫn bị cảnh báo', () => {
    const c = ai.normalize({ guest_name: null, amount_vnd: 500_000, needs_review: false, warnings: [] }, 'năm trăm nghìn');
    expect(c.warnings).toContain('name_missing');
    expect(c.needs_review).toBe(true);
  });
});

describe('Đọc tên phong bì (parseEnvelopeOutput / normalizeImageBase64)', () => {
  const fenced = '```json\n{"names":[{"name":"nguyễn thị lan","confidence":0.9}],"relationship_guess":"Đồng nghiệp","has_amount_text":true}\n```';

  it('JSON trong code fence + chữ thừa', () => {
    const r = parseEnvelopeOutput('Đây là kết quả:\n' + fenced + '\nHết.');
    expect(r).toEqual({
      names: [{ name: 'Nguyễn Thị Lan', confidence: 0.9 }],
      best_name: 'Nguyễn Thị Lan',
      relationship_guess: 'đồng nghiệp',
      has_amount_text: true,
      amount: null,
    });
  });

  it('rác / JSON hỏng / rỗng -> best_name null, không ném lỗi', () => {
    for (const raw of ['', 'xin lỗi, tôi không đọc được', '{"names":[{"name":', null, undefined, '[1,2]']) {
      expect(parseEnvelopeOutput(raw as any)).toEqual({
        names: [],
        best_name: null,
        relationship_guess: null,
        has_amount_text: false,
        amount: null,
      });
    }
  });

  it('giữ dấu tiếng Việt, viết hoa chữ đầu, bỏ lời chúc/số điện thoại/số tiền', () => {
    const r = parseEnvelopeOutput(
      JSON.stringify({
        names: [
          { name: 'Mừng hạnh phúc', confidence: 0.99 },
          { name: '0912345678', confidence: 0.9 },
          { name: '500.000đ', confidence: 0.9 },
          { name: 'TRẦN ĐÌNH PHÚC', confidence: 0.8 },
          { name: 'null', confidence: 0.7 },
        ],
      }),
    );
    expect(r.names).toEqual([{ name: 'Trần Đình Phúc', confidence: 0.8 }]);
    expect(r.best_name).toBe('Trần Đình Phúc');
  });

  it('nhiều tên -> tối đa 3, sắp theo confidence giảm dần, bỏ trùng', () => {
    const r = parseEnvelopeOutput(
      JSON.stringify({
        names: [
          { name: 'An', confidence: 0.2 },
          { name: 'Bình', confidence: 0.9 },
          { name: 'bình', confidence: 0.95 },
          { name: 'Chi', confidence: 0.5 },
          { name: 'Dũng', confidence: 0.4 },
        ],
      }),
    );
    expect(r.names.map((n) => n.name)).toEqual(['Bình', 'Chi', 'Dũng']);
    expect(r.best_name).toBe('Bình');
  });

  it('relationship_guess "null"/không rõ -> null; has_amount_text chỉ true khi đúng true', () => {
    const r = parseEnvelopeOutput('{"names":[],"relationship_guess":"không rõ","has_amount_text":"yes"}');
    expect(r.relationship_guess).toBeNull();
    expect(r.has_amount_text).toBe(false);
  });

  it('amount: số / chuỗi có dấu chấm -> số nguyên; âm, 0, rác -> null; có amount thì has_amount_text = true', () => {
    const ok = parseEnvelopeOutput('{"names":[],"amount":200000}');
    expect(ok.amount).toBe(200000);
    expect(ok.has_amount_text).toBe(true);
    expect(parseEnvelopeOutput('{"names":[],"amount":"1.500.000"}').amount).toBe(1500000);
    for (const bad of ['-5', '0', 'abc', 'null', '1e15']) {
      expect(parseEnvelopeOutput(`{"names":[],"amount":${JSON.stringify(bad)}}`).amount).toBeNull();
    }
    expect(parseEnvelopeOutput('{"names":[],"amount":null}').amount).toBeNull();
  });

  it('tên có xưng hô ("Con bác Hằng") được giữ nguyên', () => {
    const r = parseEnvelopeOutput('{"names":[{"name":"con bác hằng","confidence":0.8}]}');
    expect(r.best_name).toBe('Con Bác Hằng');
  });

  it('base64: bỏ tiền tố data:, tính đúng kích thước giải mã', () => {
    const b64 = Buffer.from('hello world').toString('base64');
    const n = normalizeImageBase64('data:image/jpeg;base64,' + b64);
    expect(n.base64).toBe(b64);
    expect(n.bytes).toBe(11);
  });

  it('base64: rỗng / ký tự lạ bị từ chối', () => {
    expect(() => normalizeImageBase64('   ')).toThrow('empty');
    expect(() => normalizeImageBase64('data:image/png;base64,')).toThrow('empty');
    expect(() => normalizeImageBase64('abc$%^')).toThrow('invalid');
  });

  it('AiService.readEnvelope dùng provider mock (JSON trong "ảnh")', async () => {
    const img = Buffer.from(fenced).toString('base64');
    const r = await ai.readEnvelope(img, 'image/jpeg');
    expect(r.best_name).toBe('Nguyễn Thị Lan');
    const none = await ai.readEnvelope(Buffer.from([1, 2, 3, 4]).toString('base64'), 'image/png');
    expect(none.best_name).toBeNull();
  });

  it('oversize bị từ chối 413 image_too_large (EnvelopeService), không gọi quota/provider', async () => {
    const quotas = { reserve: jest.fn(), release: jest.fn() };
    const small = { ...cfg, maxEnvelopeImageBytes: 8 };
    const svc = new EnvelopeService(ai, quotas as any, small);
    await expect(svc.read('u', { image_base64: Buffer.alloc(100).toString('base64') })).rejects.toMatchObject({
      status: 413,
      code: 'image_too_large',
    });
    expect(quotas.reserve).not.toHaveBeenCalled();
    await expect(svc.read('u', { image_base64: '' })).rejects.toMatchObject({ status: 400 });
  });

  it('lỗi provider -> 502 và hoàn lại lượt', async () => {
    const quotas = { reserve: jest.fn(), release: jest.fn() };
    const failing = new AiService(new MockSttProvider(), new RuleExtractionProvider(), cfg, {
      name: 'x',
      readEnvelope: async () => {
        throw new Error('boom');
      },
    });
    const svc = new EnvelopeService(failing, quotas as any, cfg);
    await expect(svc.read('u', { image_base64: Buffer.alloc(10).toString('base64') })).rejects.toMatchObject({ status: 502 });
    expect(quotas.release).toHaveBeenCalledWith('u', 'photo');
  });
});

describe('F-17 đa tiền tệ / đa ngôn ngữ', () => {
  const t = (text: string, locale: string, currency: string) => ai.processText(text, { locale, currency }).then((r) => r.candidate);

  it('en + USD: twenty dollars = 20, tiền USD', async () => {
    const c = await t('Uncle Tom twenty dollars', 'en-US', 'USD');
    expect(c).toMatchObject({ amount_vnd: 20, currency: 'USD', needs_review: false });
  });
  it('ko + KRW: 삼만 원 = 30000', async () => {
    const c = await t('김민수 삼만 원', 'ko-KR', 'KRW');
    expect(c).toMatchObject({ amount_vnd: 30000, currency: 'KRW', needs_review: false });
  });
  it('nói tiền khác tiền sự kiện -> currency_mismatch, giữ số, cần duyệt', async () => {
    const c = await t('Tom twenty dollars', 'en', 'KRW');
    expect(c.amount_vnd).toBe(20);
    expect(c.warnings).toContain('currency_mismatch');
    expect(c.needs_review).toBe(true);
  });
  it('vượt mức tối đa theo tiền tệ -> amount_out_of_range', async () => {
    const c = await t('Tom 5 million dollars', 'en', 'USD');
    expect(c.amount_vnd).toBeNull();
    expect(c.warnings).toContain('amount_out_of_range');
  });
  it('client không gửi locale/currency: như cũ (vi/VND)', async () => {
    const r = await ai.processText('Anh Hùng năm trăm');
    expect(r.candidate).toMatchObject({ amount_vnd: 500_000, currency: 'VND' });
  });
});

describe('F-17 nói lệch tiền / lệch ngôn ngữ + prompt LLM', () => {
  const t = (text: string, locale: string, currency: string) => ai.processText(text, { locale, currency }).then((r) => r.candidate);
  it('app vi, sự kiện VND, nói "hai mươi đô la" -> cảnh báo, buộc duyệt, không quy đổi', async () => {
    const c = await t('Anh Nam hai mươi đô la', 'vi', 'VND');
    expect(c.warnings).toContain('currency_mismatch');
    expect(c.needs_review).toBe(true);
    expect(c.currency).toBe('VND');
  });
  it('app vi, sự kiện USD, "hai mươi đô la" = 20 USD', async () => {
    const c = await t('Anh Nam hai mươi đô la', 'vi', 'USD');
    expect(c).toMatchObject({ amount_vnd: 20, currency: 'USD', needs_review: false });
  });
  it('"năm trăm yên" (có dấu) khi sự kiện VND -> currency_mismatch', async () => {
    const c = await t('Anh Nam năm trăm yên', 'vi', 'VND');
    expect(c.warnings).toContain('currency_mismatch');
  });
  it('sự kiện JPY, "năm trăm yên" = 500 JPY không cảnh báo', async () => {
    const c = await t('Anh Nam năm trăm yên', 'vi', 'JPY');
    expect(c).toMatchObject({ amount_vnd: 500, currency: 'JPY', needs_review: false });
  });
  it('prompt: vi+VND có luật currency_mismatch; ngôn ngữ khác có tiền sự kiện + luật số trần', () => {
    const { systemPromptFor } = require('./providers');
    expect(systemPromptFor({ locale: 'vi', currency: 'VND' })).toContain('currency_mismatch');
    const p = systemPromptFor({ locale: 'en-US', currency: 'USD' });
    expect(p).toContain('"USD"');
    expect(p).toContain('currency_mismatch');
    expect(p).toContain('exact amount in units');
    expect(systemPromptFor({ locale: 'ko', currency: 'VND' })).toContain('thousands');
  });
});
