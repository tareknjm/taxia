/**
 * Refuse de démarrer en production avec une configuration de démonstration.
 * Renvoie la liste des problèmes ; vide si tout est acceptable.
 */
export function productionProblems(env: NodeJS.ProcessEnv): string[] {
  if (env.NODE_ENV !== 'production') return [];
  const problems: string[] = [];
  const secret = env.JWT_SECRET ?? '';
  if (secret.length < 32) problems.push('JWT_SECRET doit faire au moins 32 caractères');
  if (/dev-only|changeme|secret$/i.test(secret)) problems.push('JWT_SECRET ressemble à une valeur de démonstration');
  const db = env.DATABASE_URL ?? '';
  if (!db) problems.push('DATABASE_URL est obligatoire');
  if (/taxi_dev|:password@|:postgres@/.test(db)) problems.push('DATABASE_URL utilise un mot de passe de démonstration');
  if ((env.CORS_ORIGINS ?? '').split(',').some((o) => o.trim() === '*'))
    problems.push('CORS_ORIGINS ne doit pas contenir « * »');
  return problems;
}
