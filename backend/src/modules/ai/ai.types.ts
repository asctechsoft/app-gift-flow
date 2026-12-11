import type { AmountCtx } from './amount';
import type { FxInfo } from './fx.service';

/** Kết quả trích xuất cho MỘT phong bì / MỘT lượt nói (prompt contract). */
export interface Candidate {
  guest_name: string | null;
  relationship_label: string | null;
  amount_vnd: number | null;
  /** ISO 4217 của sự kiện; amount_vnd (tên cũ) tính theo tiền này (F-17). */
  currency: string;
  needs_review: boolean;
  warnings: string[];
  /** Có khi số tiền đã được quy đổi từ tiền người nói sang tiền sự kiện (F-17b). */
  fx?: FxInfo;
}

export interface SttResult {
  transcript: string;
  /** token/giây audio dùng để theo dõi chi phí (nếu provider trả về) */
  usage?: number;
}

/** Interface để thay nhà cung cấp STT/LLM sau benchmark, không hardcode tên model. */
export interface SttProvider {
  readonly name: string;
  transcribe(audio: Buffer, mime: string, hint?: string): Promise<SttResult>;
}

export interface ExtractionProvider {
  readonly name: string;
  extract(transcript: string, ctx?: AmountCtx): Promise<Candidate>;
}

/** Đọc ảnh phong bì: trả văn bản thô của model (JSON mong đợi; parse phòng thủ ở AiService). */
export interface VisionProvider {
  readonly name: string;
  readEnvelope(imageBase64: string, mime: string): Promise<string>;
}

export const VISION_PROVIDER = 'VISION_PROVIDER';
export const STT_PROVIDER = 'STT_PROVIDER';
export const EXTRACTION_PROVIDER = 'EXTRACTION_PROVIDER';

export class ProviderError extends Error {
  constructor(
    message: string,
    public readonly retryable = false,
  ) {
    super(message);
  }
}
