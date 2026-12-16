import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { FastifyAdapter, NestFastifyApplication } from '@nestjs/platform-fastify';
import { AppModule } from './app.module';

async function bootstrap() {
  const app = await NestFactory.create<NestFastifyApplication>(AppModule, new FastifyAdapter());
  // Applications web : ports locaux en développement, origines déclarées en production.
  const origins = process.env.CORS_ORIGINS?.split(',').map((o) => o.trim());
  app.enableCors({
    origin: origins ?? (process.env.NODE_ENV === 'production' ? false : /^http:\/\/localhost:\d+$/),
    methods: ['GET', 'POST', 'PUT'],
  });
  await app.listen(Number(process.env.PORT ?? 3100), '0.0.0.0');
}
bootstrap();
