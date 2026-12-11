import { MigrationInterface, QueryRunner } from 'typeorm';

/** Đa tiền tệ (F-17): mỗi sự kiện / lời mời một tiền; dữ liệu cũ là VND. */
export class AddCurrency1730000000006 implements MigrationInterface {
  name = 'AddCurrency1730000000006';

  public async up(q: QueryRunner): Promise<void> {
    await q.query("ALTER TABLE events ADD COLUMN currency varchar(3) NOT NULL DEFAULT 'VND'");
    await q.query("ALTER TABLE invitations ADD COLUMN currency varchar(3) NOT NULL DEFAULT 'VND'");
  }

  public async down(q: QueryRunner): Promise<void> {
    await q.query('ALTER TABLE invitations DROP COLUMN currency');
    await q.query('ALTER TABLE events DROP COLUMN currency');
  }
}
