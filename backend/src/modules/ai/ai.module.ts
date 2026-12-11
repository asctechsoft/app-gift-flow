import { Module } from '@nestjs/common';
import { AppConfig, CONFIG } from '../../config/config';
import { AiService } from './ai.service';
import { FxService } from './fx.service';
import { EXTRACTION_PROVIDER, STT_PROVIDER, VISION_PROVIDER } from './ai.types';
import { MockSttProvider, OpenAiExtractionProvider, OpenAiSttProvider } from './providers';
import { RuleExtractionProvider } from './rule-extraction';
import { MockVisionProvider, OpenAiVisionProvider } from './vision-provider';

@Module({
  providers: [
    AiService,
    FxService,
    {
      provide: STT_PROVIDER,
      inject: [CONFIG],
      useFactory: (cfg: AppConfig) => (cfg.aiProvider === 'openai' ? new OpenAiSttProvider(cfg) : new MockSttProvider()),
    },
    {
      provide: EXTRACTION_PROVIDER,
      inject: [CONFIG],
      useFactory: (cfg: AppConfig) =>
        cfg.aiProvider === 'openai' ? new OpenAiExtractionProvider(cfg) : new RuleExtractionProvider(),
    },
    {
      provide: VISION_PROVIDER,
      inject: [CONFIG],
      useFactory: (cfg: AppConfig) =>
        cfg.aiProvider === 'openai' ? new OpenAiVisionProvider(cfg) : new MockVisionProvider(),
    },
  ],
  exports: [AiService, FxService],
})
export class AiModule {}
