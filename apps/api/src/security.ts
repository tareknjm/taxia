import type { FastifyInstance } from 'fastify';

/**
 * En-têtes de sécurité sur toutes les réponses. Pas de CSP stricte : Flutter web charge du WebAssembly
 * et des polices depuis la même origine ; la protection principale reste l'authentification par jeton.
 */
export function securityHeaders(fastify: FastifyInstance) {
  fastify.addHook('onSend', (_req, reply, _payload, done) => {
    reply
      .header('x-content-type-options', 'nosniff')
      .header('x-frame-options', 'DENY')
      .header('referrer-policy', 'no-referrer')
      .header('permissions-policy', 'camera=(), microphone=(), geolocation=(self)')
      .header('cross-origin-opener-policy', 'same-origin');
    done();
  });
}
