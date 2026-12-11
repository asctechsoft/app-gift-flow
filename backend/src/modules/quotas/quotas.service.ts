import { Inject, Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { AppError } from '../../common/app-error';
import { AppConfig, CONFIG } from '../../config/config';
import { UsageQuota, User } from '../../database/entities';
import { AiKind, EXPIRED_LIMITS, Plan, PlanLimits, UNLIMITED, limitsOf, normalizePlan, trialEndsAt } from './plan-limits';

export const currentPeriod = (d = new Date()) => d.toISOString().slice(0, 7);

/** Kỳ "ngày" của quota toàn hệ thống: D + yymmdd (7 ký tự, vừa cột period). */
export const dayPeriod = (d = new Date()) => 'D' + d.toISOString().slice(2, 10).replace(/-/g, '');
const GLOBAL_OWNER = '__global__';
const GLOBAL_KIND = 'ai';

/**
 * Quota AI theo NGÀY (UTC) và theo gói (BR-47), kiểm soát hoàn toàn ở server (BR12): trừ nguyên tử.
 * Mỗi loại (photo/voice) có bộ đếm riêng; hạn mức lấy từ gói hiện tại của người dùng.
 * Gói Free chỉ dùng thử [FREE_TRIAL_DAYS] ngày kể từ lúc tạo tài khoản; hết hạn thì không thêm phong bì / dùng AI.
 */
@Injectable()
export class QuotasService {
  constructor(
    @InjectRepository(UsageQuota) private readonly repo: Repository<UsageQuota>,
    @InjectRepository(User) private readonly users: Repository<User>,
    @Inject(CONFIG) private readonly cfg: AppConfig,
  ) {}

  async planOf(ownerId: string): Promise<Plan> {
    const u = await this.users.findOne({ where: { id: ownerId }, select: { id: true, plan: true, planExpiresAt: true } });
    if (u?.planExpiresAt && u.planExpiresAt.getTime() < Date.now()) return 'free'; // gói trả phí đã hết hạn
    return normalizePlan(u?.plan);
  }

  /** Trạng thái dùng thử: chỉ có nghĩa với gói Free (gói trả phí còn hạn: không có dùng thử). */
  async trialOf(ownerId: string): Promise<{ plan: Plan; trialEndsAt: Date | null; trialExpired: boolean }> {
    const plan = await this.planOf(ownerId);
    if (plan !== 'free') return { plan, trialEndsAt: null, trialExpired: false };
    const u = await this.users.findOne({ where: { id: ownerId }, select: { id: true, createdAt: true } });
    if (!u) return { plan, trialEndsAt: null, trialExpired: false };
    const ends = trialEndsAt(u.createdAt);
    return { plan, trialEndsAt: ends, trialExpired: ends.getTime() < Date.now() };
  }

  async limitsFor(ownerId: string): Promise<PlanLimits> {
    const t = await this.trialOf(ownerId);
    return t.trialExpired ? EXPIRED_LIMITS : limitsOf(t.plan);
  }

  /** Tạo dòng nếu chưa có và đồng bộ hạn mức theo gói hiện tại (đổi gói giữa tháng có hiệu lực ngay). */
  private async ensureRow(ownerId: string, period: string, kind: string, limit: number): Promise<void> {
    const exists = await this.repo.exist({ where: { ownerId, period, kind } });
    if (!exists) {
      try {
        await this.repo.insert({ ownerId, period, kind, quotaLimit: limit, used: 0 });
        return;
      } catch {
        /* đã có request khác tạo - bỏ qua */
      }
    }
    await this.repo.update({ ownerId, period, kind }, { quotaLimit: limit });
  }

  /** Số đã dùng / hạn mức của một loại trong HÔM NAY (limit -1 = không giới hạn). */
  private async usage(ownerId: string, kind: AiKind, limit: number) {
    const period = dayPeriod();
    const row = await this.repo.findOne({ where: { ownerId, period, kind } });
    return { limit, used: row?.used ?? 0 };
  }

  /** Ảnh chụp trạng thái gói + hạn mức + đã dùng (trả về trong GET /me). */
  async overview(ownerId: string) {
    const t = await this.trialOf(ownerId);
    const plan = t.plan;
    const l = t.trialExpired ? EXPIRED_LIMITS : limitsOf(plan);
    return {
      plan,
      period: dayPeriod(),
      trialEndsAt: t.trialEndsAt,
      trialExpired: t.trialExpired,
      limits: {
        max_gifts: l.maxGifts,
        ai_photo: await this.usage(ownerId, 'photo', l.photo),
        ai_voice: await this.usage(ownerId, 'voice', l.voice),
      },
    };
  }

  /**
   * Công tắc ngắt chi phí: tổng lượt AI của TOÀN hệ thống mỗi ngày. Hết trần -> 429 ai_capacity
   * cho mọi người dùng, kể cả khi ai đó tạo hàng loạt tài khoản để lách quota từng người.
   */
  private async reserveGlobal(): Promise<void> {
    const limit = this.cfg.aiGlobalDailyLimit;
    if (limit <= 0) return;
    const period = dayPeriod();
    const exists = await this.repo.exist({ where: { ownerId: GLOBAL_OWNER, period, kind: GLOBAL_KIND } });
    if (!exists) {
      try {
        await this.repo.insert({ ownerId: GLOBAL_OWNER, period, kind: GLOBAL_KIND, quotaLimit: limit, used: 0 });
      } catch {
        /* request khác đã tạo */
      }
    }
    const res = await this.repo
      .createQueryBuilder()
      .update(UsageQuota)
      .set({ used: () => 'used + 1' })
      .where('owner_id = :ownerId AND period = :period AND kind = :kind AND used < quota_limit', {
        ownerId: GLOBAL_OWNER,
        period,
        kind: GLOBAL_KIND,
      })
      .execute();
    if (!res.affected) {
      throw new AppError(429, 'ai_capacity', 'Hệ thống AI đang quá tải hôm nay, vui lòng thử lại ngày mai hoặc nhập tay');
    }
  }

  private async releaseGlobal(): Promise<void> {
    if (this.cfg.aiGlobalDailyLimit <= 0) return;
    await this.repo
      .createQueryBuilder()
      .update(UsageQuota)
      .set({ used: () => 'used - 1' })
      .where('owner_id = :ownerId AND period = :period AND kind = :kind AND used > 0', {
        ownerId: GLOBAL_OWNER,
        period: dayPeriod(),
        kind: GLOBAL_KIND,
      })
      .execute();
  }

  /**
   * Giữ chỗ 1 lượt AI loại [kind]: hết hạn dùng thử -> 403 trial_expired; hết hạn mức NGÀY ->
   * 429 quota_exceeded; hạn mức không giới hạn (voice gói Pro) vẫn chịu trần toàn hệ thống.
   * UPDATE ... WHERE used < limit (nguyên tử, không race).
   */
  async reserve(ownerId: string, kind: AiKind): Promise<void> {
    const t = await this.trialOf(ownerId);
    if (t.trialExpired) {
      throw new AppError(403, 'trial_expired', 'Đã hết 20 ngày dùng thử, hãy nâng cấp gói Basic hoặc Pro để tiếp tục');
    }
    const limit = limitsOf(t.plan)[kind];
    if (limit !== UNLIMITED) {
      const period = dayPeriod();
      await this.ensureRow(ownerId, period, kind, limit);
      const res = await this.repo
        .createQueryBuilder()
        .update(UsageQuota)
        .set({ used: () => 'used + 1' })
        .where('owner_id = :ownerId AND period = :period AND kind = :kind AND used < quota_limit', { ownerId, period, kind })
        .execute();
      if (!res.affected) {
        throw new AppError(429, 'quota_exceeded', 'Bạn đã dùng hết lượt AI hôm nay');
      }
    }
    try {
      await this.reserveGlobal();
    } catch (e) {
      await this.releaseUser(ownerId, kind); // không trừ lượt của người dùng khi hệ thống hết trần
      throw e;
    }
  }

  private async releaseUser(ownerId: string, kind: AiKind): Promise<void> {
    await this.repo
      .createQueryBuilder()
      .update(UsageQuota)
      .set({ used: () => 'used - 1' })
      .where('owner_id = :ownerId AND period = :period AND kind = :kind AND used > 0', {
        ownerId,
        period: dayPeriod(),
        kind,
      })
      .execute();
  }

  /** Trả lại lượt khi nhà cung cấp AI lỗi (không phát sinh chi phí). */
  async release(ownerId: string, kind: AiKind): Promise<void> {
    await this.releaseUser(ownerId, kind);
    await this.releaseGlobal();
  }
}
