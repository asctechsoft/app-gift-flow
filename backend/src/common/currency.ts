/**
 * Đa tiền tệ (F-17, BR-48): số tiền luôn là số nguyên theo đơn vị chính của tiền (không xu/cent).
 * Trần xấp xỉ 40.000 USD; VND dùng trần cấu hình MAX_AMOUNT_VND.
 */
export const CURRENCY_MAX: Record<string, number> = {
  VND: 1_000_000_000,
  USD: 50_000,
  EUR: 50_000,
  KRW: 50_000_000,
  JPY: 5_000_000,
  CNY: 1_000_000,
  TWD: 1_000_000,
  HKD: 1_000_000,
  IDR: 1_000_000_000,
  SGD: 50_000,
  MYR: 200_000,
  THB: 1_000_000,
  PHP: 2_000_000,
  GBP: 50_000,
  AUD: 50_000,
  CAD: 50_000,
  RUB: 3_000_000,
  TRY: 1_000_000,
  SAR: 200_000,
  IRR: 1_000_000_000,
};

export const SUPPORTED_CURRENCIES = Object.keys(CURRENCY_MAX);
export const DEFAULT_CURRENCY = 'VND';

export const normalizeCurrency = (c?: string | null): string => {
  const u = (c ?? '').trim().toUpperCase();
  return u in CURRENCY_MAX ? u : DEFAULT_CURRENCY;
};

/** Trần một khoản theo tiền tệ; VND dùng [vndMax] (cấu hình). */
export const maxAmountFor = (currency: string | null | undefined, vndMax: number): number => {
  const c = normalizeCurrency(currency);
  return c === 'VND' ? vndMax : CURRENCY_MAX[c];
};
