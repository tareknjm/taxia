import { z } from 'zod';

export const lonSchema = z.number().min(-180).max(180);
export const latSchema = z.number().min(-90).max(90);
export const pointSchema = z.object({ lon: lonSchema, lat: latSchema });
