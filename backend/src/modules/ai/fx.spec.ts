import { loadConfig } from '../../config/config';
import { AiService } from './ai.service';
import { FxService, roundForCurrency } from './fx.service';
import { MockSttProvider } from './providers';
import { RuleExtractionProvider } from './rule-extraction';
import { MockVisionProvider } from './vision-provider';

const cfg = loadConfig({
  JWT_ACCESS_SECRET: 'x'.repeat(40),
  AI_PROVIDER: 'mock',
  DB_TYPE: 'sqljs',
} as NodeJS.ProcessEnv);

const mk = (fx?: FxService) => new AiService(new MockSttProvider(), new RuleExtractionProvider(), cfg, new MockVisionProvider(), fx);
const ai = mk(new FxService()); // mock => bảng tĩnh, không gọi mạng
const t = (text: string, locale: string, currency: string) => ai.processText(text, { locale, currency }).then((r) => r.candidate);

describe('F-17b quy đổi tiền người nói -> tiền sự kiện', () => {
  it('app vi, sự kiện VND, "100 đô la" -> 2.600.000 đ, giữ số gốc + tỷ giá, buộc duyệt', async () => {
    const c = await t('Anh Hùng mừng 100 đô la', 'vi', 'VND');
    expect(c.amount_vnd).toBe(2_600_000);
    expect(c.currency).toBe('VND');
    expect(c.needs_review).toBe(true);
    expect(c.warnings).toContain('currency_converted');
    expect(c.warnings).not.toContain('currency_mismatch');
    expect(c.fx).toMatchObject({ from: 'USD', to: 'VND', original_amount: 100, rate: 26000, source: 'static' });
  });
  it('"100 đô" (STT bỏ "la") vẫn là đô la: quy đổi 2.600.000 đ, buộc duyệt', async () => {
    const c = await t('Anh Hùng mừng 100 đô', 'vi', 'VND');
    expect(c.amount_vnd).toBe(2_600_000);
    expect(c.fx).toMatchObject({ from: 'USD', original_amount: 100 });
    expect(c.needs_review).toBe(true);
  });
  it('"một trăm đô" / "100 đồ la" cũng là USD', async () => {
    expect((await t('Anh Hùng mừng một trăm đô', 'vi', 'VND')).amount_vnd).toBe(2_600_000);
    expect((await t('Anh Hùng mừng 100 đồ la', 'vi', 'VND')).amount_vnd).toBe(2_600_000);
  });
  it('"hai triệu đô" / "đồng" -> số lớn, vẫn là đồng, KHÔNG quy đổi', async () => {
    const c = await t('Anh Hùng mừng hai triệu đô', 'vi', 'VND');
    expect(c.amount_vnd).toBe(2_000_000);
    expect(c.fx).toBeUndefined();
    const d = await t('Anh Hùng mừng 500 nghìn đồng', 'vi', 'VND');
    expect(d.amount_vnd).toBe(500_000);
    expect(d.fx).toBeUndefined();
  });
  it('sự kiện USD, "100 đô" = 100 USD, không quy đổi', async () => {
    const c = await t('Anh Hùng mừng 100 đô', 'vi', 'USD');
    expect(c.amount_vnd).toBe(100);
    expect(c.fx).toBeUndefined();
  });
  it('LLM tự thêm currency_mismatch mà server không thấy tiền lạ -> bỏ', async () => {
    const raw = { guest_name: 'Hùng', relationship_label: null, amount_vnd: 500_000, currency: 'VND', needs_review: true, warnings: ['currency_mismatch'] };
    const c = ai.normalize(raw as never, 'Anh Hùng mừng 500 nghìn', { locale: 'vi', currency: 'VND' });
    expect(c.warnings).not.toContain('currency_mismatch');
  });
  it('en, sự kiện KRW, "twenty dollars" -> làm tròn nghìn (27.600 -> 28.000)', async () => {
    const c = await t('Tom twenty dollars', 'en', 'KRW');
    expect(c.amount_vnd).toBe(28_000);
    expect(c.fx?.from).toBe('USD');
  });
  it('vi, sự kiện USD, "năm trăm yên" -> 500 JPY ≈ 3 USD (tiền nhỏ làm tròn nguyên)', async () => {
    const c = await t('Anh Nam năm trăm yên', 'vi', 'USD');
    expect(c.amount_vnd).toBe(3);
    expect(c.fx).toMatchObject({ from: 'JPY', to: 'USD', original_amount: 500 });
  });
  it('đúng tiền sự kiện: không quy đổi, không cần duyệt', async () => {
    const c = await t('Tom twenty dollars', 'en', 'USD');
    expect(c).toMatchObject({ amount_vnd: 20, needs_review: false });
    expect(c.fx).toBeUndefined();
  });
  it('quy đổi vượt trần -> amount_out_of_range, bỏ số', async () => {
    const c = await t('Tom 90000 dollars', 'en', 'KRW'); // 90.000 USD ≈ 124 triệu KRW > 50 triệu
    expect(c.amount_vnd).toBeNull();
    expect(c.warnings).toContain('amount_out_of_range');
  });
  it('không có dịch vụ tỷ giá / không có tỷ giá: giữ số + currency_mismatch (BR-48)', async () => {
    const noFx = mk();
    const c = await noFx.processText('Tom twenty dollars', { locale: 'en', currency: 'KRW' }).then((r) => r.candidate);
    expect(c.amount_vnd).toBe(20);
    expect(c.warnings).toContain('currency_mismatch');
    const nullFx = mk({ convert: async () => null } as unknown as FxService);
    const d = await nullFx.processText('Tom twenty dollars', { locale: 'en', currency: 'KRW' }).then((r) => r.candidate);
    expect(d.amount_vnd).toBe(20);
    expect(d.warnings).toContain('currency_mismatch');
  });
  it('số mơ hồ (không có số tiền) không quy đổi', async () => {
    const c = await t('Anh Nam mừng dollars', 'vi', 'VND');
    expect(c.fx).toBeUndefined();
  });
});

describe('FxService', () => {
  const live = { aiProvider: 'openai', fxApiUrl: 'http://fx.test/latest' } as never;
  const realFetch = global.fetch;
  afterEach(() => {
    global.fetch = realFetch;
  });

  it('lấy tỷ giá từ API, cache (gọi 1 lần), chéo cặp EUR->VND', async () => {
    const f = jest.fn(async () => ({
      ok: true,
      json: async () => ({ rates: { USD: 1, VND: 25000, EUR: 0.5 }, time_last_update_utc: 'Wed, 09 Dec 2026 00:00:01 +0000' }),
    }));
    global.fetch = f as never;
    const fx = new FxService(live);
    const r = await fx.rate('EUR', 'VND');
    expect(r).toMatchObject({ rate: 50000, source: 'live', asOf: '2026-12-09' });
    await fx.rate('USD', 'VND');
    expect(f).toHaveBeenCalledTimes(1);
  });
  it('API lỗi + chưa có cache -> bảng tĩnh', async () => {
    global.fetch = (async () => {
      throw new Error('down');
    }) as never;
    const r = await new FxService(live).rate('USD', 'VND');
    expect(r).toMatchObject({ rate: 26000, source: 'static' });
  });
  it('tiền lạ -> null', async () => {
    expect(await new FxService().rate('XXX', 'VND')).toBeNull();
  });
  it('làm tròn theo tiền đích', () => {
    expect(roundForCurrency(2_612_345, 'VND')).toBe(2_612_000);
    expect(roundForCurrency(27_600, 'KRW')).toBe(28_000);
    expect(roundForCurrency(3.33, 'USD')).toBe(3);
    expect(roundForCurrency(0.2, 'USD')).toBe(1);
  });
});

describe('F-17b với đầu ra LLM thật (giả lập)', () => {
  const llm = (amount: number | null, warnings: string[]) => ({
    name: 'stub',
    extract: async () => ({ guest_name: 'Anh Hùng', relationship_label: null, amount_vnd: amount, currency: 'VND', needs_review: true, warnings }),
  });
  const run = (text: string, amount: number | null, warnings: string[]) =>
    new AiService(new MockSttProvider(), llm(amount, warnings) as never, cfg, new MockVisionProvider(), new FxService())
      .processText(text, { locale: 'vi', currency: 'VND' })
      .then((r) => r.candidate);
  it.each([
    ['Anh Hùng mừng 100 đô la', 100, ['currency_mismatch']],
    ['Anh Hùng mừng 100 đô la', 100000, []],
    ['Anh Hùng mừng 100 đô', 100, ['currency_mismatch']],
    ['Anh Hùng mừng 100 đô', 100000, []],
    ['Anh Hùng mừng một trăm đô', 100, ['currency_mismatch']],
  ])('%s (LLM=%s %j) -> 2.600.000 + fx', async (text, amount, warnings) => {
    const c = await run(text, amount as number, warnings as string[]);
    expect(c.amount_vnd).toBe(2_600_000);
    expect(c.fx?.from).toBe('USD');
    expect(c.warnings).toContain('currency_converted');
    expect(c.needs_review).toBe(true);
  });
  it('hai triệu đô: giữ 2.000.000', async () => {
    const c = await run('Anh Hùng mừng hai triệu đô', 2_000_000, []);
    expect(c.amount_vnd).toBe(2_000_000);
    expect(c.fx).toBeUndefined();
  });
});
