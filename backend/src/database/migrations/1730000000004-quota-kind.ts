import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Quota AI tách theo loại (photo / voice) cho gói Basic/Pro (BR-47). Dòng cũ giữ `kind = 'ai'`
 * (dùng cho trần toàn hệ thống theo ngày); khoá duy nhất đổi thành (owner, period, kind).
 */
export class QuotaKind1730000000004 implements MigrationInterface {
  name = 'QuotaKind1730000000004';

  public async up(q: QueryRunner): Promise<void> {
    await q.query("ALTER TABLE usage_quotas ADD COLUMN kind varchar(10) NOT NULL DEFAULT 'ai'");
    await q.query('DROP INDEX uq_quota_owner_period');
    await q.query('CREATE UNIQUE INDEX uq_quota_owner_period_kind ON usage_quotas (owner_id, period, kind)');
  }

  public async down(q: QueryRunner): Promise<void> {
    await q.query("DELETE FROM usage_quotas WHERE kind <> 'ai'");
    await q.query('DROP INDEX uq_quota_owner_period_kind');
    await q.query('CREATE UNIQUE INDEX uq_quota_owner_period ON usage_quotas (owner_id, period)');
    await q.query('ALTER TABLE usage_quotas DROP COLUMN kind');
  }
}
