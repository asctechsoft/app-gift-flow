import { Inject, Injectable, Logger, Optional } from '@nestjs/common';
import { AppConfig, CONFIG } from '../../config/config';

/** Tỷ giá một cặp tiền (F-17b). */
export interface FxRate {
  rate: number; // 1 [from] = rate [to]
  asOf: string; // ISO date của bảng tỷ giá
  source: 'live' | 'cache' | 'static';
}

/** Thông tin quy đổi trả về cho client để hiển thị / lưu đối soát. */
export interface FxInfo {
  from: string;
  to: string;
  original_amount: number;
  rate: number;
  as_of: string;
  source: FxRate['source'];
}

/**
 * Bảng tỷ giá dự phòng (số đơn vị tiền / 1 USD), chỉ dùng khi API tỷ giá lỗi và chưa có cache.
 * Xấp xỉ; người dùng luôn duyệt tay số đã quy đổi nên sai lệch nhỏ không tự ghi vào tổng.
 */
export const STATIC_PER_USD: Record<string, number> = {
  USD: 1,
  VND: 26000,
  EUR: 0.92,
  KRW: 1380,
  JPY: 150,
  CNY: 7.2,
  TWD: 32,
  HKD: 7.8,
  IDR: 16000,
  SGD: 1.35,
  MYR: 4.6,
  THB: 35,
  PHP: 57,
  GBP: 0.78,
  AUD: 1.52,
  CAD: 1.37,
  RUB: 92,
  TRY: 34,
  SAR: 3.75,
  IRR: 42000,
};

const TTL_MS = 12 * 60 * 60 * 1000;
const ROUND_1000 = new Set(['VND', 'IDR', 'KRW', 'IRR']);

/** Làm tròn số đã quy đổi theo tiền đích: VND/IDR/KRW/IRR tròn nghìn, còn lại số nguyên. */
export function roundForCurrency(value: number, currency: string): number {
  if (ROUND_1000.has(currency) && value >= 1000) return Math.round(value / 1000) * 1000;
  return Math.max(1, Math.round(value));
}

@Injectable()
export class FxService {
  private readonly log = new Logger('Fx');
  private table: { perUsd: Record<string, number>; asOf: string; fetchedAt: number } | null = null;
  private inflight: Promise<void> | null = null;

  constructor(@Optional() @Inject(CONFIG) private readonly cfg?: AppConfig) {}

  /** Chỉ gọi mạng khi bật (không phải mock/test) và có URL. */
  private get liveEnabled(): boolean {
    return !!this.cfg && this.cfg.aiProvider === 'openai' && !!this.cfg.fxApiUrl;
  }

  private async refresh(): Promise<void> {
    if (!this.liveEnabled) return;
    if (!this.inflight) {
      this.inflight = (async () => {
        try {
          const res = await fetch(this.cfg!.fxApiUrl, { signal: AbortSignal.timeout(4000) });
          if (!res.ok) throw new Error(`HTTP ${res.status}`);
          const j = (await res.json()) as { rates?: Record<string, number>; time_last_update_utc?: string };
          if (!j.rates || typeof j.rates.VND !== 'number') throw new Error('bad payload');
          this.table = {
            perUsd: { ...j.rates, USD: 1 },
            asOf: new Date(j.time_last_update_utc ?? Date.now()).toISOString().slice(0, 10),
            fetchedAt: Date.now(),
          };
        } catch (e) {
          this.log.warn(`fx refresh failed: ${(e as Error).message}`);
        } finally {
          this.inflight = null;
        }
      })();
    }
    await this.inflight;
  }

  /** 1 [from] = ? [to]; null nếu không biết tiền nào đó. */
  async rate(from: string, to: string): Promise<FxRate | null> {
    if (from === to) return { rate: 1, asOf: new Date().toISOString().slice(0, 10), source: 'static' };
    const stale = !this.table || Date.now() - this.table.fetchedAt > TTL_MS;
    if (stale) await this.refresh();
    const live = this.table;
    const pick = (perUsd: Record<string, number>): number | null => {
      const a = perUsd[from];
      const b = perUsd[to];
      return a > 0 && b > 0 ? b / a : null;
    };
    if (live) {
      const r = pick(live.perUsd);
      if (r) return { rate: r, asOf: live.asOf, source: Date.now() - live.fetchedAt <= TTL_MS ? 'live' : 'cache' };
    }
    const r = pick(STATIC_PER_USD);
    return r ? { rate: r, asOf: 'static', source: 'static' } : null;
  }

  /** Quy đổi [amount] từ [from] sang [to]; null nếu không có tỷ giá. */
  async convert(amount: number, from: string, to: string): Promise<{ amount: number; info: FxInfo } | null> {
    const fx = await this.rate(from, to);
    if (!fx) return null;
    return {
      amount: roundForCurrency(amount * fx.rate, to),
      info: { from, to, original_amount: amount, rate: fx.rate, as_of: fx.asOf, source: fx.source },
    };
  }
}
