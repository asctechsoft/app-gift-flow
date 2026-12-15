import { Inject, Injectable, Logger } from '@nestjs/common';
import { AppError, badRequest } from '../../common/app-error';
import { AppConfig, CONFIG } from '../../config/config';
import { EnvelopeResult, normalizeImageBase64 } from '../ai/envelope';
import { AiService } from '../ai/ai.service';
import { QuotasService } from '../quotas/quotas.service';
import { ReadEnvelopeDto } from './envelope.dto';

/**
 * Đọc TÊN người tặng từ ảnh phong bì. Không lưu ảnh; trả thêm số tiền gợi ý (nếu đọc được).
 * Tính vào cùng quota người dùng + trần AI toàn hệ thống như parse-gift (QuotasService.reserve).
 * Log chỉ ghi kích thước + kết quả, không bao giờ ghi ảnh/base64/tên.
 */
@Injectable()
export class EnvelopeService {
  private readonly log = new Logger('Envelope');

  constructor(
    private readonly ai: AiService,
    private readonly quotas: QuotasService,
    @Inject(CONFIG) private readonly cfg: AppConfig,
  ) {}

  async read(ownerId: string, dto: ReadEnvelopeDto): Promise<EnvelopeResult> {
    let img;
    try {
      img = normalizeImageBase64(dto.image_base64);
    } catch (e) {
      throw (e as Error).message === 'empty'
        ? badRequest('image_empty', 'Ảnh trống')
        : badRequest('image_invalid', 'image_base64 không hợp lệ (chỉ nhận base64, không kèm tiền tố data:)');
    }
    if (img.bytes > this.cfg.maxEnvelopeImageBytes) {
      throw new AppError(413, 'image_too_large', 'Ảnh quá lớn (tối đa 2.5 MB)');
    }
    const mime = dto.mime ?? 'image/jpeg';

    await this.quotas.reserve(ownerId, 'photo'); // atomic: 403 plan_required / 429 quota_exceeded / ai_capacity
    let result: EnvelopeResult;
    try {
      result = await this.ai.readEnvelope(img.base64, mime);
    } catch (e) {
      this.log.warn(`envelope provider failed bytes=${img.bytes}: ${(e as Error).message}`);
      await this.quotas.release(ownerId, 'photo'); // lỗi nhà cung cấp: không tính lượt
      throw new AppError(502, 'provider_error', 'Dịch vụ AI tạm thời lỗi, hãy thử lại');
    }
    this.log.log(`envelope bytes=${img.bytes} mime=${mime} names=${result.names.length} amount_text=${result.has_amount_text}`);
    return result;
  }
}
