import * as fs from 'fs';

/** Nạp .env (nếu có) rồi đọc cấu hình một lần. Mọi secret chỉ đến từ môi trường. */
function loadDotEnv(): void {
  try {
    if (fs.existsSync('.env')) (process as any).loadEnvFile('.env');
  } catch {
    /* .env hỏng/không có: dùng env hệ thống */
  }
}
loadDotEnv();

const num = (v: string | undefined, d: number): number => {
  const n = Number(v);
  return v !== undefined && v !== '' && Number.isFinite(n) ? n : d;
};
const bool = (v: string | undefined, d: boolean): boolean =>
  v === undefined || v === '' ? d : ['1', 'true', 'yes'].includes(v.toLowerCase());

export interface AppConfig {
  nodeEnv: string;
  isProd: boolean;
  port: number;
  dbType: 'postgres' | 'sqljs';
  databaseUrl: string;
  sqljsFile: string;
  jwtAccessSecret: string;
  jwtAccessTtl: number;
  refreshTtlDays: number;
  aiProvider: 'mock' | 'openai';
  openaiApiKey: string;
  openaiBaseUrl: string;
  sttModel: string;
  llmModel: string;
  /** Model có vision cho /v1/ai/read-envelope. Mặc định = LLM_MODEL. */
  visionModel: string;
  /** Kích thước tối đa ảnh phong bì sau giải mã base64 (byte). */
  maxEnvelopeImageBytes: number;
  aiTimeoutMs: number;
  aiMaxRetries: number;
  quotaLimit: number;
  maxAmountVnd: number;
  /** API tỷ giá (JSON {rates:{USD:1,VND:..}}), F-17b. Rỗng = chỉ dùng bảng tĩnh. */
  fxApiUrl: string;
  maxAudioBytes: number;
  maxAudioSeconds: number;
  duplicateWindowMinutes: number;
  storeTranscript: boolean;
  throttleLimit: number;
  throttleTtl: number;
  exportDir: string;
  exportTtlMinutes: number;
  corsOrigins: string[];
  docsEnabled: boolean;
  googleClientIds: string[];
  /** off | monitor | enforce - xem AppCheckGuard. */
  appCheckMode: 'off' | 'monitor' | 'enforce';
  /** Số dự án Firebase (project number) - dùng kiểm tra iss/aud của App Check token. */
  firebaseProjectNumber: string;
  /** Danh sách app id Firebase được phép (claim sub). Trống = chấp nhận mọi app của dự án. */
  appCheckAppIds: string[];
  /** Trần tổng số lượt AI/ngày của TOÀN hệ thống (công tắc ngắt chi phí OpenAI). 0 = không giới hạn. */
  aiGlobalDailyLimit: number;
  /** Số tài khoản khách MỚI tối đa mỗi IP mỗi ngày (chống tạo hàng loạt để lách quota). */
  newGuestsPerIpPerDay: number;
  /** Cho phép app tự đặt gói qua PUT /v1/me/plan (CHỈ để demo/test khi chưa có xác minh Google Play - BR-46). PHẢI tắt khi IAP thật. */
  demoPlanEnabled: boolean;
  /** Google Play: package name, service account (JSON hoặc đường dẫn file) và product id đăng ký tương ứng từng gói. */
  playPackageName: string;
  playServiceAccount: string;
  playBasicProductId: string;
  playProProductId: string;
}

export function loadConfig(env: NodeJS.ProcessEnv = process.env): AppConfig {
  const nodeEnv = env.NODE_ENV ?? 'development';
  const isProd = nodeEnv === 'production';
  const cfg: AppConfig = {
    nodeEnv,
    isProd,
    port: num(env.PORT, 3000),
    dbType: env.DB_TYPE === 'postgres' ? 'postgres' : 'sqljs',
    databaseUrl: env.DATABASE_URL ?? '',
    sqljsFile: env.SQLJS_FILE ?? './data/giftflow.sqlite',
    jwtAccessSecret: env.JWT_ACCESS_SECRET ?? '',
    jwtAccessTtl: num(env.JWT_ACCESS_TTL_SECONDS, 900),
    refreshTtlDays: num(env.REFRESH_TTL_DAYS, 30),
    aiProvider: env.AI_PROVIDER === 'openai' ? 'openai' : 'mock',
    openaiApiKey: env.OPENAI_API_KEY ?? '',
    openaiBaseUrl: (env.OPENAI_BASE_URL ?? 'https://api.openai.com/v1').replace(/\/$/, ''),
    sttModel: env.STT_MODEL ?? '',
    llmModel: env.LLM_MODEL ?? '',
    visionModel: (env.AI_VISION_MODEL ?? '').trim() || (env.LLM_MODEL ?? ''),
    maxEnvelopeImageBytes: num(env.MAX_ENVELOPE_IMAGE_BYTES, 2_621_440),
    aiTimeoutMs: num(env.AI_TIMEOUT_MS, 25000),
    aiMaxRetries: num(env.AI_MAX_RETRIES, 1),
    quotaLimit: num(env.QUOTA_LIMIT_PER_PERIOD, 300),
    maxAmountVnd: num(env.MAX_AMOUNT_VND, 1_000_000_000),
    fxApiUrl: env.FX_API_URL ?? 'https://open.er-api.com/v6/latest/USD',
    maxAudioBytes: num(env.MAX_AUDIO_BYTES, 3 * 1024 * 1024),
    maxAudioSeconds: num(env.MAX_AUDIO_SECONDS, 30),
    duplicateWindowMinutes: num(env.DUPLICATE_WINDOW_MINUTES, 10),
    storeTranscript: bool(env.STORE_TRANSCRIPT, true),
    throttleLimit: num(env.THROTTLE_LIMIT, 120),
    throttleTtl: num(env.THROTTLE_TTL_SECONDS, 60),
    exportDir: env.EXPORT_DIR ?? './exports',
    exportTtlMinutes: num(env.EXPORT_TTL_MINUTES, 30),
    corsOrigins: (env.CORS_ORIGINS ?? '').split(',').map((s) => s.trim()).filter(Boolean),
    docsEnabled: bool(env.DOCS_ENABLED, !isProd),
    googleClientIds: (env.GOOGLE_CLIENT_IDS ?? '').split(',').map((x) => x.trim()).filter(Boolean),
    appCheckMode: (['monitor', 'enforce'] as const).find((m) => m === env.APP_CHECK_MODE) ?? 'off',
    firebaseProjectNumber: (env.FIREBASE_PROJECT_NUMBER ?? '').trim(),
    appCheckAppIds: (env.APP_CHECK_APP_IDS ?? '').split(',').map((x) => x.trim()).filter(Boolean),
    aiGlobalDailyLimit: num(env.AI_GLOBAL_DAILY_LIMIT, 3000),
    newGuestsPerIpPerDay: num(env.NEW_GUESTS_PER_IP_PER_DAY, 20),
    demoPlanEnabled: bool(env.DEMO_PLAN_ENABLED, false),
    playPackageName: env.PLAY_PACKAGE_NAME ?? 'com.asc.gift_flow',
    playServiceAccount: (env.PLAY_SERVICE_ACCOUNT ?? '').trim(),
    playBasicProductId: env.PLAY_BASIC_PRODUCT_ID ?? 'giftflow_basic_monthly',
    playProProductId: env.PLAY_PRO_PRODUCT_ID ?? 'giftflow_pro_monthly',
  };
  validateConfig(cfg);
  return cfg;
}

/** Fail-fast: không chạy production với cấu hình thiếu/không an toàn. */
export function validateConfig(c: AppConfig): void {
  const problems: string[] = [];
  if (!c.jwtAccessSecret || c.jwtAccessSecret.length < 32) {
    problems.push('JWT_ACCESS_SECRET phải có ít nhất 32 ký tự');
  }
  if (c.isProd && c.jwtAccessSecret.includes('change-me')) {
    problems.push('JWT_ACCESS_SECRET vẫn là giá trị mẫu');
  }
  if (c.dbType === 'postgres' && !c.databaseUrl) problems.push('Thiếu DATABASE_URL');
  if (c.aiProvider === 'openai') {
    if (!c.openaiApiKey) problems.push('AI_PROVIDER=openai nhưng chưa có OPENAI_API_KEY');
    if (!c.sttModel || !c.llmModel) problems.push('Thiếu STT_MODEL / LLM_MODEL');
  }
  if (c.appCheckMode !== 'off' && !/^[0-9]{6,}$/.test(c.firebaseProjectNumber)) {
    problems.push('APP_CHECK_MODE bật nhưng thiếu/sai FIREBASE_PROJECT_NUMBER (số dự án Firebase)');
  }
  if (problems.length) {
    throw new Error('Cấu hình không hợp lệ:\n - ' + problems.join('\n - '));
  }
}

export const CONFIG = 'APP_CONFIG';
