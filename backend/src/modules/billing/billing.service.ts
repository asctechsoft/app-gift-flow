import { Inject, Injectable, Logger } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { readFileSync } from 'fs';
import { GoogleAuth } from 'google-auth-library';
import { Repository } from 'typeorm';
import { AppError } from '../../common/app-error';
import { AppConfig, CONFIG } from '../../config/config';
import { User } from '../../database/entities';
import { Plan } from '../quotas/plan-limits';

/** Trạng thái đăng ký (subscriptionsv2) còn quyền lợi. */
const ACTIVE_STATES = new Set(['SUBSCRIPTION_STATE_ACTIVE', 'SUBSCRIPTION_STATE_IN_GRACE_PERIOD', 'SUBSCRIPTION_STATE_CANCELED']);

interface SubscriptionV2 {
  subscriptionState?: string;
  acknowledgementState?: string;
  lineItems?: { productId?: string; expiryTime?: string }[];
}

/** Xác minh biên lai đăng ký Google Play phía server rồi cấp gói (BR-46/47). */
@Injectable()
export class BillingService {
  private readonly log = new Logger(BillingService.name);
  private auth?: GoogleAuth;

  constructor(
    @Inject(CONFIG) private readonly cfg: AppConfig,
    @InjectRepository(User) private readonly users: Repository<User>,
  ) {}

  private planOfProduct(productId: string): Plan | null {
    if (productId === this.cfg.playProProductId) return 'pro';
    if (productId === this.cfg.playBasicProductId) return 'basic';
    return null;
  }

  private client(): GoogleAuth {
    if (this.auth) return this.auth;
    const raw = this.cfg.playServiceAccount;
    if (!raw) throw new AppError(503, 'billing_not_configured', 'Thanh toán Google Play chưa được cấu hình (PLAY_SERVICE_ACCOUNT)');
    const json = raw.startsWith('{') ? raw : readFileSync(raw, 'utf8');
    this.auth = new GoogleAuth({ credentials: JSON.parse(json), scopes: ['https://www.googleapis.com/auth/androidpublisher'] });
    return this.auth;
  }

  private async api<T>(method: 'GET' | 'POST', path: string, body?: unknown): Promise<T> {
    const c = await this.client().getClient();
    const url = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${encodeURIComponent(this.cfg.playPackageName)}/${path}`;
    const res = await c.request<T>({ url, method, data: body, validateStatus: () => true });
    if (res.status >= 400) {
      this.log.warn(`Play API ${res.status} ${path.split('/')[0]}`);
      throw new AppError(res.status === 404 || res.status === 410 ? 400 : 502, 'invalid_purchase', 'Không xác minh được giao dịch Google Play');
    }
    return res.data;
  }

  /** App gửi purchase token sau khi mua / khôi phục: kiểm tra với Google rồi đặt gói + hạn. */
  async verify(userId: string, productId: string, purchaseToken: string): Promise<{ plan: Plan; expires_at: string | null }> {
    const plan = this.planOfProduct(productId);
    if (!plan) throw new AppError(400, 'unknown_product', 'Sản phẩm không hợp lệ');

    const sub = await this.api<SubscriptionV2>('GET', `purchases/subscriptionsv2/tokens/${encodeURIComponent(purchaseToken)}`);
    const item = sub.lineItems?.find((l) => l.productId === productId);
    const expiry = item?.expiryTime ? new Date(item.expiryTime) : null;
    if (!item || !expiry || !ACTIVE_STATES.has(sub.subscriptionState ?? '') || expiry.getTime() < Date.now()) {
      throw new AppError(402, 'purchase_not_active', 'Gói đăng ký chưa có hiệu lực hoặc đã hết hạn');
    }

    // Một purchase token chỉ thuộc một tài khoản (chống chia sẻ gói qua nhiều tài khoản).
    const other = await this.users.findOne({ where: { playPurchaseToken: purchaseToken } });
    if (other && other.id !== userId) throw new AppError(409, 'purchase_used', 'Giao dịch này đã gắn với tài khoản khác');

    if (sub.acknowledgementState === 'ACKNOWLEDGEMENT_STATE_PENDING') {
      // Google tự hoàn tiền nếu không xác nhận trong 3 ngày.
      await this.api('POST', `purchases/subscriptions/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}:acknowledge`, {});
    }
    await this.users.update({ id: userId }, { plan, planExpiresAt: expiry, playPurchaseToken: purchaseToken });
    return { plan, expires_at: expiry.toISOString() };
  }
}
