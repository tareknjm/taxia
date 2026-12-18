import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { FastifyAdapter, NestFastifyApplication } from '@nestjs/platform-fastify';
import { AppModule } from './app.module';
import { productionProblems } from './production';
import { securityHeaders } from './security';
import { serveWebApp } from './web-app';

async function bootstrap() {
  const problems = productionProblems(process.env);
  if (problems.length) throw new Error(`Configuration de production refusée :\n - ${problems.join('\n - ')}`);
  const app = await NestFactory.create<NestFastifyApplication>(AppModule, new FastifyAdapter());
  // Applications web : ports locaux en développement, origines déclarées en production.
  const origins = process.env.CORS_ORIGINS?.split(',').map((o) => o.trim());
  app.enableCors({
    origin: origins ?? (process.env.NODE_ENV === 'production' ? false : /^http:\/\/localhost:\d+$/),
    methods: ['GET', 'POST', 'PUT'],
  });
  securityHeaders(app.getHttpAdapter().getInstance());
  // L'application Blasa (passager et chauffeur) est servie à la même adresse que l'API.
  const web = serveWebApp(app.getHttpAdapter().getInstance());
  const port = Number(process.env.PORT ?? 3100);
  await app.listen(port, '0.0.0.0');
  console.log(web ? `Blasa : http://localhost:${port}` : `API : http://localhost:${port} (application non construite : npm run app:build)`);
}
bootstrap();
