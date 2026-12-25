function positive(name: string, fallback: number): number {
  const raw = process.env[name];
  if (raw === undefined || raw === '') return fallback;
  const value = Number(raw);
  if (!Number.isFinite(value) || value <= 0) throw new Error(`${name} doit être un nombre positif`);
  return value;
}

/** Paramètres pilotes du CDC (§07), modifiables par variable d'environnement. */
export const config = {
  /** Distance maximale entre un point et la ligne. */
  corridorM: positive('CORRIDOR_M', 200),
  /** Détour additionnel maximal d'un trajet croisé. */
  maxDetourS: positive('MAX_DETOUR_S', 120),
  /** Montée acceptée jusqu'à cette distance derrière le taxi : client et taxi au même endroit, à la station. */
  boardingToleranceM: positive('BOARDING_TOLERANCE_M', 50),
  /** Taxi considéré comme arrivé au point de montée ; il doit s'en éloigner du double pour ne plus l'être. */
  arrivalM: positive('ARRIVAL_M', 100),
  /** Attente due au client, taxi sur place, avant de pouvoir le déclarer absent. */
  noShowWaitS: positive('NO_SHOW_WAIT_S', 120),
  /** Au-delà, la position est périmée et le taxi sort de la recherche. */
  positionTtlS: positive('POSITION_TTL_S', 20),
  /** Temps laissé au chauffeur pour répondre. */
  responseTtlS: positive('RESPONSE_TTL_S', 30),
  /** Hypothèses d'estimation, en attendant les temps réels d'OSRM (S11). */
  avgSpeedKmh: positive('AVG_SPEED_KMH', 25),
  roadFactor: positive('ROAD_FACTOR', 1.3),
  /** Prévision : nombre minimal de demandes passées par ligne pour que l'estimation ait un sens. */
  forecastMinEvents: positive('FORECAST_MIN_EVENTS', 20),
  /** Une prévision plus vieille que cela n'est plus proposée aux chauffeurs. */
  forecastMaxAgeH: positive('FORECAST_MAX_AGE_H', 36),
  /** Connexion : échecs tolérés par adresse e-mail et par adresse IP avant blocage temporaire. */
  loginMaxFailures: positive('LOGIN_MAX_FAILURES', 5),
  loginMaxFailuresPerIp: positive('LOGIN_MAX_FAILURES_PER_IP', 30),
  loginWindowS: positive('LOGIN_WINDOW_S', 900),
  /** Inscriptions par adresse IP et par heure. */
  registerPerHour: positive('REGISTER_LIMIT_PER_HOUR', 20),
};
