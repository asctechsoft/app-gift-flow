import { INestApplication, ValidationPipe } from '@nestjs/common';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import { json } from 'express';
import helmet from 'helmet';
import { AppConfig } from './config/config';
import { AllExceptionsFilter } from './common/http-exception.filter';
import { requestIdMiddleware } from './common/request-id.middleware';

/** Dùng chung giữa main.ts và e2e test để hành vi y hệt production. */
export function configureApp(app: INestApplication, cfg: AppConfig): void {
  const http = app.getHttpAdapter().getInstance();
  if (cfg.isProd) http.set('trust proxy', 1); // sau Caddy/Nginx -> rate limit theo IP thật
  http.disable('x-powered-by');

  app.use(requestIdMiddleware);
  // Ảnh phong bì (<= 2.5MB ~ 3.4MB base64) cần trần JSON lớn hơn mặc định 100kb; CHỈ cho route này.
  // Đăng ký trước body parser mặc định của Nest (parser mặc định bỏ qua khi body đã được đọc).
  app.use('/v1/ai/read-envelope', json({ limit: '4mb' }));
  // Nest bỏ qua parser mặc định nếu thấy jsonParser đã đăng ký -> tự đăng ký lại parser chung (100kb như mặc định).
  app.use(json({ limit: '100kb' }));
  app.use(helmet());
  // App mobile không dựa vào CORS để bảo mật; chỉ mở cho origin cấu hình (web admin/staging).
  app.enableCors({ origin: cfg.corsOrigins.length ? cfg.corsOrigins : false });
  app.useGlobalFilters(new AllExceptionsFilter());
  app.useGlobalPipes(
    new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true, transform: true }),
  );
  app.enableShutdownHooks();
}

export function setupSwagger(app: INestApplication) {
  const doc = SwaggerModule.createDocument(
    app,
    new DocumentBuilder()
      .setTitle('GiftFlow AI API')
      .setDescription('Backend cho app GiftFlow AI - API v1')
      .setVersion('1.0.0')
      .addBearerAuth()
      .build(),
  );
  SwaggerModule.setup('docs', app, doc, { jsonDocumentUrl: 'docs/openapi.json' });
  return doc;
}
