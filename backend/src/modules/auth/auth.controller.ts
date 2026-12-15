import { Body, Controller, Delete, Get, Headers, HttpCode, Post, Put, Req, UseGuards } from '@nestjs/common';
import type { Request } from 'express';
import { JwtService } from '@nestjs/jwt';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { AppCheckGuard } from '../app-check/app-check.guard';
import { AuthService } from './auth.service';
import { GoogleAuthDto, GoogleLoginDto, GuestAuthDto, RefreshDto, SetPlanDto } from './auth.dto';
import { AuthUser, CurrentUser, JwtAuthGuard } from './jwt-auth.guard';

@ApiTags('auth')
@Controller('v1')
export class AuthController {
  constructor(
    private readonly auth: AuthService,
    private readonly jwt: JwtService,
  ) {}

  @Post('auth/guest')
  @UseGuards(AppCheckGuard)
  @HttpCode(200)
  @Throttle({ default: { limit: () => Number(process.env.THROTTLE_GUEST_LIMIT ?? 10), ttl: 60_000 } })
  guest(@Body() dto: GuestAuthDto, @Req() req: Request) {
    return this.auth.guest(dto.device_id, req.ip ?? 'unknown');
  }

  /** Gửi kèm Authorization (guest) để gộp dữ liệu guest vào tài khoản Google. */
  @Post('auth/google')
  @UseGuards(AppCheckGuard)
  @HttpCode(200)
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  async google(@Body() dto: GoogleLoginDto, @Headers('authorization') authz?: string) {
    return this.auth.loginGoogle(dto.id_token, await this.guestIdOf(authz), dto.merge ?? true);
  }

  /** Xem trước (không tạo tài khoản, không gộp): tài khoản Google đã có dữ liệu chưa? */
  @Post('auth/google/preview')
  @UseGuards(AppCheckGuard)
  @HttpCode(200)
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  async googlePreview(@Body() dto: GoogleAuthDto, @Headers('authorization') authz?: string) {
    return this.auth.previewGoogle(dto.id_token, await this.guestIdOf(authz));
  }

  private async guestIdOf(authz?: string): Promise<string | undefined> {
    const token = authz?.startsWith('Bearer ') ? authz.slice(7).trim() : undefined;
    if (!token) return undefined;
    try {
      const p = await this.jwt.verifyAsync<{ sub: string; typ: string }>(token);
      return p.typ === 'access' ? p.sub : undefined;
    } catch {
      return undefined; // token khách hết hạn: bỏ qua, chỉ đăng nhập
    }
  }

  @Post('auth/refresh')
  @HttpCode(200)
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  refresh(@Body() dto: RefreshDto) {
    return this.auth.rotate(dto.refresh_token);
  }

  @Get('me')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  me(@CurrentUser() user: AuthUser) {
    return this.auth.me(user.id);
  }

  /**
   * Trang web xóa tài khoản (Google Play yêu cầu có đường dẫn công khai).
   * Không dùng App Check vì trình duyệt không có; chống lạm dụng bằng giới hạn tần suất
   * và bằng việc phải có Google ID token hợp lệ của đúng tài khoản.
   */
  @Post('account/delete-request')
  @HttpCode(200)
  @Throttle({ default: { limit: 5, ttl: 60_000 } })
  deleteByWeb(@Body() dto: GoogleAuthDto) {
    return this.auth.deleteAccountByGoogle(dto.id_token);
  }

  /** Xóa tài khoản và toàn bộ dữ liệu (không hoàn tác). */
  @Delete('me')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  deleteMe(@CurrentUser() user: AuthUser) {
    return this.auth.deleteAccount(user.id);
  }

  @Put('me/plan')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  setPlan(@CurrentUser() user: AuthUser, @Body() dto: SetPlanDto) {
    return this.auth.setPlan(user.id, dto.plan);
  }
}
