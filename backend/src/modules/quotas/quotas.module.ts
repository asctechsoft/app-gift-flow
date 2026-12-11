import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { UsageQuota, User } from '../../database/entities';
import { QuotasService } from './quotas.service';

@Module({
  imports: [TypeOrmModule.forFeature([UsageQuota, User])],
  providers: [QuotasService],
  exports: [QuotasService],
})
export class QuotasModule {}
