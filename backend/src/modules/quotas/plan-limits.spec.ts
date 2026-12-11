import { EXPIRED_LIMITS, FREE_TRIAL_DAYS, PLAN_LIMITS, UNLIMITED, limitsOf, normalizePlan, trialEndsAt } from './plan-limits';

describe('plan-limits (BR-47)', () => {
  it('hạn mức đúng theo gói đã chốt', () => {
    expect(PLAN_LIMITS.free).toEqual({ maxGifts: 30, photo: 5, voice: 15 });
    expect(PLAN_LIMITS.basic).toEqual({ maxGifts: 150, photo: 10, voice: 30 });
    expect(PLAN_LIMITS.pro).toEqual({ maxGifts: 500, photo: 30, voice: UNLIMITED });
  });

  it('gói lạ hoặc thiếu coi như free', () => {
    expect(normalizePlan(undefined)).toBe('free');
    expect(normalizePlan('lifetime')).toBe('free');
    expect(normalizePlan('pro')).toBe('pro');
    expect(limitsOf(null).maxGifts).toBe(PLAN_LIMITS.free.maxGifts);
  });

  it('dùng thử Free 20 ngày; hết hạn thì không thêm phong bì / không AI', () => {
    expect(FREE_TRIAL_DAYS).toBe(20);
    const created = new Date('2026-12-01T00:00:00Z');
    expect(trialEndsAt(created).toISOString()).toBe('2026-12-21T00:00:00.000Z');
    expect(EXPIRED_LIMITS).toEqual({ maxGifts: 0, photo: 0, voice: 0 });
  });
});
