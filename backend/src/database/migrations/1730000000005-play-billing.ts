import { MigrationInterface, QueryRunner } from 'typeorm';

/** Thanh toán Google Play: hạn gói + purchase token gần nhất trên users. */
export class PlayBilling1730000000005 implements MigrationInterface {
  name = 'PlayBilling1730000000005';

  public async up(q: QueryRunner): Promise<void> {
    await q.query('ALTER TABLE users ADD COLUMN plan_expires_at timestamp NULL');
    await q.query('ALTER TABLE users ADD COLUMN play_purchase_token varchar(256) NULL');
  }

  public async down(q: QueryRunner): Promise<void> {
    await q.query('ALTER TABLE users DROP COLUMN play_purchase_token');
    await q.query('ALTER TABLE users DROP COLUMN plan_expires_at');
  }
}
