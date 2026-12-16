-- BF1-RG02 : une ligne n'est jamais modifiée sur place. Corriger un tracé crée une nouvelle version,
-- les courses passées gardent la leur. Une seule version publiée à la fois.
ALTER TABLE lines DROP CONSTRAINT lines_city_id_label_direction_key;
ALTER TABLE lines ADD CONSTRAINT line_version_unique UNIQUE (city_id, label, direction, version);
CREATE UNIQUE INDEX one_published_line_version ON lines (city_id, label, direction) WHERE published;
