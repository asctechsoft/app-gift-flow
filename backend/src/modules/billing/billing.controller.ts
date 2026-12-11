import { Body, Controller, HttpCode, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiProperty, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { IsString, MaxLength, MinLength } from 'class-validator';
import { AuthService } from '../auth/auth.service';
import { AuthUser, CurrentUser, JwtAuthGuard } from '../auth/jwt-auth.guard';
import { BillingService } from './billing.service';

export class VerifyPurchaseDto {
  @ApiProperty() @IsString() @MinLength(3) @MaxLength(100) product_id: string;
  @ApiProperty() @IsString() @MinLength(10) @MaxLength(256) purchase_token: string;
}

@ApiTags('billing')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('v1/billing')
export class BillingController {
  constructor(
    private readonly billing: BillingService,
    private readonly auth: AuthService,
  ) {}

  /** Xác minh giao dịch Google Play và cấp gói; trả lại hồ sơ /me mới. */
  @Post('verify')
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  async verify(@CurrentUser() u: AuthUser, @Body() dto: VerifyPurchaseDto) {
    await this.billing.verify(u.id, dto.product_id, dto.purchase_token);
    return this.auth.me(u.id);
  }
}
