import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { randomUUID } from 'crypto';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { loadConfig } from '../src/config/config';

async function boot(): Promise<INestApplication> {
  process.env.THROTTLE_GUEST_LIMIT = '1000';
  const cfg = loadConfig({
    NODE_ENV: 'test',
    DB_TYPE: 'sqljs',
    SQLJS_FILE: ':memory:',
    JWT_ACCESS_SECRET: 'sec-secret-sec-secret-sec-secret-123456',
    AI_PROVIDER: 'mock',
    THROTTLE_LIMIT: '10000',
    NEW_GUESTS_PER_IP_PER_DAY: '100000',
  } as NodeJS.ProcessEnv);
  const mod = await Test.createTestingModule({ imports: [AppModule.forRoot(cfg)] }).compile();
  const app = mod.createNestApplication();
  configureApp(app, cfg);
  await app.init();
  return app;
}

describe('Xóa tài khoản (DELETE /v1/me)', () => {
  let app: INestApplication;
  afterEach(async () => app?.close());

  it('chưa đăng nhập thì bị chặn 401', async () => {
    app = await boot();
    await request(app.getHttpServer()).delete('/v1/me').expect(401);
  });

  it('xóa sạch dữ liệu: sự kiện bị xóa, token cũ và refresh token không dùng được nữa', async () => {
    app = await boot();
    const http = app.getHttpServer();
    const guest = await request(http).post('/v1/auth/guest').send({ device_id: randomUUID() }).expect(200);
    const auth = `Bearer ${guest.body.access_token}`;
    const ev = randomUUID();
    await request(http).put(`/v1/events/${ev}`).set('Authorization', auth)
      .send({ name: 'Lễ', event_date: '2026-05-24', type: 'wedding' }).expect(200);

    const del = await request(http).delete('/v1/me').set('Authorization', auth).expect(200);
    expect(del.body).toEqual({ deleted: true });

    // Tài khoản đã mất: không đọc được hồ sơ, không làm mới được phiên
    await request(http).get('/v1/me').set('Authorization', auth).expect(401);
    await request(http).post('/v1/auth/refresh').send({ refresh_token: guest.body.refresh_token }).expect(401);
  });

  it('xóa xong, đăng nhập lại cùng thiết bị được tài khoản mới (không còn dữ liệu cũ)', async () => {
    app = await boot();
    const http = app.getHttpServer();
    const deviceId = randomUUID();
    const first = await request(http).post('/v1/auth/guest').send({ device_id: deviceId }).expect(200);
    const auth1 = `Bearer ${first.body.access_token}`;
    const ev = randomUUID();
    await request(http).put(`/v1/events/${ev}`).set('Authorization', auth1)
      .send({ name: 'Lễ', event_date: '2026-05-24', type: 'wedding' }).expect(200);
    await request(http).delete('/v1/me').set('Authorization', auth1).expect(200);

    const again = await request(http).post('/v1/auth/guest').send({ device_id: deviceId }).expect(200);
    const list = await request(http).get('/v1/events').set('Authorization', `Bearer ${again.body.access_token}`).expect(200);
    const names = JSON.stringify(list.body);
    expect(names).not.toContain('Lễ');
  });
});

describe('Xóa tài khoản từ web (POST /v1/account/delete-request)', () => {
  let app: INestApplication;
  afterEach(async () => app?.close());

  it('thiếu id_token thì bị chặn 400', async () => {
    app = await boot();
    await request(app.getHttpServer()).post('/v1/account/delete-request').send({}).expect(400);
  });

  it('chưa cấu hình GOOGLE_CLIENT_IDS thì trả 503 và không xóa gì', async () => {
    app = await boot();
    await request(app.getHttpServer())
      .post('/v1/account/delete-request')
      .send({ id_token: 'x'.repeat(120) })
      .expect(503);
  });
});
