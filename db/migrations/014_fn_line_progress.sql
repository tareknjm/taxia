-- Progression (0 à 1) d'un point projeté sur une ligne, mesurée en mètres.
-- En degrés (4326), 1° de longitude est plus court que 1° de latitude : la projection d'un point
-- sur un tracé en diagonale serait faussée. On passe donc par l'UTM 29N, zone de Rabat.
CREATE FUNCTION fn_line_progress(p_line geometry, p_point geometry)
RETURNS double precision LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
  SELECT ST_LineLocatePoint(ST_Transform(p_line, 32629), ST_Transform(p_point, 32629));
$$;

-- Les arrêts déjà enregistrés utilisaient l'ancienne mesure en degrés.
UPDATE line_stops s SET progress = fn_line_progress(l.geom, s.geom) FROM lines l WHERE l.id = s.line_id;
