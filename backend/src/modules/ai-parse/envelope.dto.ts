import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsNotEmpty, IsOptional, IsString } from 'class-validator';

export class ReadEnvelopeDto {
  @ApiProperty({ description: 'Ảnh phong bì dạng base64 thuần (không tiền tố data:), giải mã <= 2.5 MB' })
  @IsString()
  @IsNotEmpty()
  image_base64: string;

  @ApiPropertyOptional({ enum: ['image/jpeg', 'image/png'], default: 'image/jpeg' })
  @IsOptional()
  @IsIn(['image/jpeg', 'image/png'])
  mime?: 'image/jpeg' | 'image/png';

  @ApiPropertyOptional({ enum: ['vi'], default: 'vi' })
  @IsOptional()
  @IsIn(['vi'])
  locale?: 'vi';
}
