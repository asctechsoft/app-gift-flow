/** Gói của người dùng (BR-47). Gói lạ/thiếu coi như `free`. */
export const PLANS = ['free', 'basic', 'pro'] as const;
export type Plan = (typeof PLANS)[number];

/** Loại lượt AI tính riêng: `photo` = quét phong bì bằng ảnh; `voice` = ghi tiền mừng bằng giọng nói (+ phân tích văn bản). */
export type AiKind = 'photo' | 'voice';

/** Giá trị "không giới hạn" của một hạn mức AI. */
export const UNLIMITED = -1;

/** Số ngày dùng thử của gói Free kể từ lúc tạo tài khoản; hết hạn phải mua Basic/Pro. */
export const FREE_TRIAL_DAYS = 20;

export interface PlanLimits {
  /** Số phong bì (bản ghi quà) tối đa trên toàn bộ sự kiện của tài khoản. */
  maxGifts: number;
  /** Số ảnh phong bì gửi AI phân tích tối đa MỖI NGÀY (UTC). */
  photo: number;
  /** Số lượt ghi tiền mừng bằng giọng AI tối đa MỖI NGÀY (UTC); [UNLIMITED] = không giới hạn. */
  voice: number;
}

/**
 * Hạn mức theo gói (đã chốt, BR-47). Cả ba gói có đủ tính năng, chỉ khác hạn mức:
 * Free 30 phong bì, 15 voice + 5 ảnh/ngày; Basic 150 phong bì, 30 voice + 10 ảnh/ngày;
 * Pro 500 phong bì, voice không giới hạn, 30 ảnh/ngày.
 */
export const PLAN_LIMITS: Record<Plan, PlanLimits> = {
  free: { maxGifts: 30, photo: 5, voice: 15 },
  basic: { maxGifts: 150, photo: 10, voice: 30 },
  pro: { maxGifts: 500, photo: 30, voice: UNLIMITED },
};

/** Hạn mức khi gói Free đã hết hạn dùng thử: không thêm phong bì mới, không dùng AI. */
export const EXPIRED_LIMITS: PlanLimits = { maxGifts: 0, photo: 0, voice: 0 };

export const normalizePlan = (p?: string | null): Plan => ((PLANS as readonly string[]).includes(p ?? '') ? (p as Plan) : 'free');

export const limitsOf = (p?: string | null): PlanLimits => PLAN_LIMITS[normalizePlan(p)];

/** Thời điểm hết dùng thử của tài khoản tạo lúc [createdAt]. */
export const trialEndsAt = (createdAt: Date): Date => new Date(createdAt.getTime() + FREE_TRIAL_DAYS * 24 * 60 * 60 * 1000);
