import { loadConfig } from '../../config/config';
import { BillingService } from './billing.service';

const cfg = loadConfig({ JWT_ACCESS_SECRET: 'x'.repeat(40), PLAY_SERVICE_ACCOUNT: '{}' } as NodeJS.ProcessEnv);
const future = () => new Date(Date.now() + 86_400_000).toISOString();

function make(sub: object, other: object | null = null) {
  const users = { findOne: jest.fn().mockResolvedValue(other), update: jest.fn() };
  const calls: string[] = [];
  const svc = new BillingService(cfg, users as never);
  (svc as unknown as { api: unknown }).api = async (_m: string, path: string) => {
    calls.push(path);
    return sub;
  };
  return { svc, users, calls };
}

describe('BillingService.verify', () => {
  it('cấp gói pro khi đăng ký còn hiệu lực và xác nhận giao dịch', async () => {
    const { svc, users, calls } = make({
      subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
      acknowledgementState: 'ACKNOWLEDGEMENT_STATE_PENDING',
      lineItems: [{ productId: cfg.playProProductId, expiryTime: future() }],
    });
    const r = await svc.verify('u1', cfg.playProProductId, 'tok-1234567890');
    expect(r.plan).toBe('pro');
    expect(users.update).toHaveBeenCalledWith({ id: 'u1' }, expect.objectContaining({ plan: 'pro', playPurchaseToken: 'tok-1234567890' }));
    expect(calls.some((c) => c.endsWith(':acknowledge'))).toBe(true);
  });

  it('từ chối đăng ký đã hết hạn / bị huỷ', async () => {
    const { svc, users } = make({
      subscriptionState: 'SUBSCRIPTION_STATE_EXPIRED',
      lineItems: [{ productId: cfg.playBasicProductId, expiryTime: future() }],
    });
    await expect(svc.verify('u1', cfg.playBasicProductId, 'tok-1234567890')).rejects.toMatchObject({ code: 'purchase_not_active' });
    expect(users.update).not.toHaveBeenCalled();
  });

  it('từ chối sản phẩm lạ và token đã gắn tài khoản khác', async () => {
    const a = make({});
    await expect(a.svc.verify('u1', 'other_product', 'tok-1234567890')).rejects.toMatchObject({ code: 'unknown_product' });
    const b = make({ subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE', lineItems: [{ productId: cfg.playProProductId, expiryTime: future() }] }, { id: 'u2' });
    await expect(b.svc.verify('u1', cfg.playProProductId, 'tok-1234567890')).rejects.toMatchObject({ code: 'purchase_used' });
  });
});
