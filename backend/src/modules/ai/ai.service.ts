import { Inject, Injectable, Optional } from '@nestjs/common';
import { fold } from '../../common/text';
import { AppConfig, CONFIG } from '../../config/config';
import {
  Candidate,
  EXTRACTION_PROVIDER,
  ExtractionProvider,
  STT_PROVIDER,
  SttProvider,
  VISION_PROVIDER,
  VisionProvider,
} from './ai.types';
import { EnvelopeResult, parseEnvelopeOutput } from './envelope';
import { maxAmountFor, normalizeCurrency } from '../../common/currency';
import { AmountCtx, currencyMismatch, parseAmount, spokenCurrencyCodes } from './amount';
import { FxService } from './fx.service';

/** "đô"/"đồ" đứng một mình (không phải "đô la", không phải "đồng"). */
const DO_ALONE = /(?:^|[^\p{L}])(?:đô|đồ)(?![\p{L}])(?!\s*la(?![\p{L}]))/iu;

export interface AiOutcome {
  transcript: string;
  candidate: Candidate;
  provider: string;
}

/**
 * Pipeline: audio -> STT -> LLM JSON -> normalizer VND -> schema validator.
 * "Schema-compliant không đồng nghĩa đúng nghĩa": luôn cross-check bằng bộ phân tích
 * số tiền tiếng Việt xác định (parseVnAmount) và ép pending khi mơ hồ.
 */
@Injectable()
export class AiService {
  constructor(
    @Inject(STT_PROVIDER) private readonly stt: SttProvider,
    @Inject(EXTRACTION_PROVIDER) private readonly extractor: ExtractionProvider,
    @Inject(CONFIG) private readonly cfg: AppConfig,
    @Inject(VISION_PROVIDER) private readonly vision: VisionProvider,
    @Optional() private readonly fx?: FxService,
  ) {}

  get providerName(): string {
    return `${this.stt.name}+${this.extractor.name}`;
  }

  async process(audio: Buffer, mime: string, hint?: string, ctx: AmountCtx = {}): Promise<AiOutcome> {
    const { transcript } = await this.stt.transcribe(audio, mime, this.cfg.aiProvider === 'mock' ? hint : undefined);
    return this.processText(transcript, ctx);
  }

  /** Văn bản đã có sẵn (STT trên thiết bị) -> bỏ qua bước STT, chỉ trích xuất + chuẩn hoá. */
  async processText(transcript: string, ctx: AmountCtx = {}): Promise<AiOutcome> {
    if (!transcript || transcript.replace(/[\s.,!?…]/g, '').length < 3) {
      return {
        transcript,
        provider: this.providerName,
        candidate: {
          guest_name: null,
          relationship_label: null,
          amount_vnd: null,
          currency: normalizeCurrency(ctx.currency),
          needs_review: true,
          warnings: ['no_content'],
        },
      };
    }
    const raw = await this.extractor.extract(transcript, ctx);
    const candidate = this.normalize(raw, transcript, ctx);
    await this.applyFx(candidate, transcript);
    return { transcript, provider: this.providerName, candidate };
  }

  /**
   * F-17b: người nói nêu tiền KHÁC tiền sự kiện ("100 đô la" trong sự kiện VND) -> quy đổi theo tỷ giá.
   * Luôn buộc duyệt tay; giữ số gốc + tỷ giá trong `fx`. Không có tỷ giá -> giữ số, cảnh báo currency_mismatch (BR-48).
   */
  private async applyFx(c: Candidate, transcript: string): Promise<void> {
    if (!this.fx || !c.warnings.includes('currency_mismatch') || c.amount_vnd === null) return;
    const from = this.spokenForeignCurrency(transcript, {}, c.currency);
    if (!from || from === c.currency) return;
    const r = await this.fx.convert(c.amount_vnd, from, c.currency);
    if (!r) return;
    c.warnings = c.warnings.filter((w) => w !== 'currency_mismatch');
    if (r.amount > maxAmountFor(c.currency, this.cfg.maxAmountVnd)) {
      c.amount_vnd = null;
      c.warnings.push('amount_out_of_range');
    } else {
      c.amount_vnd = r.amount;
      c.warnings.push('currency_converted');
      c.fx = r.info;
    }
    c.needs_review = true;
  }

  /**
   * Tiền người nói nêu mà KHÁC tiền sự kiện (mã ISO), hoặc undefined.
   * "đô"/"đồ" đứng một mình sau số: là đô la Mỹ nếu đọc ra số nhỏ (<= trần USD, vd "100 đô");
   * số lớn ("hai triệu đô") coi là đồng (nhận dạng nghe nhầm "đồng"). Luôn qua duyệt tay + nút "Giữ nguyên số".
   */
  private spokenForeignCurrency(transcript: string, ctx: AmountCtx, eventCurrency: string): string | undefined {
    if (currencyMismatch(transcript, eventCurrency)) {
      return (spokenCurrencyCodes(transcript) ?? []).find((x) => normalizeCurrency(x) === x);
    }
    if (eventCurrency !== 'USD' && spokenCurrencyCodes(transcript) === null && DO_ALONE.test(transcript.normalize('NFC'))) {
      const r = parseAmount(transcript, { ...ctx, currency: 'USD' });
      if (!r.ambiguous && r.amount !== null && r.amount <= maxAmountFor('USD', this.cfg.maxAmountVnd)) return 'USD';
    }
    return undefined;
  }

  /** Chuẩn hoá + kiểm tra schema phía server; mọi nghi ngờ => needs_review. */
  normalize(raw: Partial<Candidate> | null | undefined, transcript: string, ctx: AmountCtx = {}): Candidate {
    const currency = normalizeCurrency(ctx.currency);
    const warnings = new Set<string>(Array.isArray(raw?.warnings) ? raw!.warnings.filter((w) => typeof w === 'string') : []);

    let name = typeof raw?.guest_name === 'string' ? raw.guest_name.replace(/\s+/g, ' ').trim() : '';
    if (!name || ['null', 'unknown', 'không rõ', 'khong ro'].includes(fold(name))) name = '';
    if (name.length > 200) name = name.slice(0, 200);

    let rel = typeof raw?.relationship_label === 'string' ? raw.relationship_label.trim() : '';
    if (rel.length > 100) rel = rel.slice(0, 100);

    let amount: number | null =
      typeof raw?.amount_vnd === 'number' && Number.isInteger(raw.amount_vnd) && raw.amount_vnd > 0
        ? raw.amount_vnd
        : null;

    // Cross-check bằng bộ phân tích xác định.
    // Người nói nêu tiền khác tiền sự kiện: đọc số theo ĐÚNG tiền họ nói (số trần không nhân nghìn), rồi mới quy đổi.
    const spokenCur = this.spokenForeignCurrency(transcript, ctx, currency);
    const mismatch = !!spokenCur;
    warnings.delete('currency_mismatch'); // chỉ tin phát hiện xác định phía server, không tin LLM tự thêm
    const rule = parseAmount(transcript, spokenCur ? { ...ctx, currency: spokenCur } : ctx);
    if (rule.ambiguous) {
      amount = null; // "năm trăm" - không đoán đơn vị
      warnings.add('amount_ambiguous');
    } else if (rule.amount !== null) {
      // luật xác định đọc được rõ ràng (vd "200 nghìn") -> bỏ cảnh báo mơ hồ do LLM tự thêm
      if (amount === rule.amount || amount === null) warnings.delete('amount_ambiguous');
      if (amount === null) amount = rule.amount;
      else if (amount !== rule.amount) {
        warnings.add('amount_mismatch');
        amount = rule.amount; // luật xác định ưu tiên hơn LLM, vẫn buộc duyệt tay
      }
    }
    if (rule.multiple) warnings.add('self_correction');
    // Người nói nêu tiền khác tiền của sự kiện: giữ nguyên số, KHÔNG quy đổi, buộc duyệt (BR-48).
    if (mismatch) warnings.add('currency_mismatch');

    if (amount !== null && amount > maxAmountFor(currency, this.cfg.maxAmountVnd)) {
      amount = null;
      warnings.add('amount_out_of_range');
    }
    if (amount === null && !warnings.has('amount_ambiguous') && !warnings.has('amount_out_of_range')) {
      warnings.add('amount_missing');
    }
    // Cảnh báo thiếu tên/tiền do LLM tự thêm nhưng kết quả chuẩn hoá đã có -> bỏ (tránh bắt duyệt oan).
    if (name) warnings.delete('name_missing');
    if (amount !== null) warnings.delete('amount_missing');
    if (!name) warnings.add('name_missing');
    // LLM tự đánh dấu "không chắc" mà không nêu lý do: chỉ chấp nhận bỏ qua khi bằng chứng xác định
    // đủ mạnh (số tiền khớp bộ đọc số xác định VÀ tên xuất hiện nguyên văn trong câu nói).
    const evidence =
      amount !== null && rule.amount === amount && !!name && fold(transcript).includes(fold(name));
    if (raw?.needs_review === true && warnings.size === 0 && !evidence) warnings.add('model_unsure');

    return {
      guest_name: name || null,
      relationship_label: rel || null,
      amount_vnd: amount,
      currency,
      needs_review: warnings.size > 0,
      warnings: [...warnings],
    };
  }

  get visionName(): string {
    return this.vision.name;
  }

  /** Đọc tên người tặng từ ảnh phong bì (base64 đã được chuẩn hoá/kiểm tra kích thước ở tầng gọi). */
  async readEnvelope(imageBase64: string, mime: string): Promise<EnvelopeResult> {
    const raw = await this.vision.readEnvelope(imageBase64, mime);
    return parseEnvelopeOutput(raw);
  }
}
