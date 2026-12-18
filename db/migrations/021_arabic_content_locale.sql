-- Contenu en arabe : le nom des lignes et des arrêts, saisi par l'administrateur (facultatif, le français sert de repli).
ALTER TABLE lines      ADD COLUMN label_ar     text,
                       ADD COLUMN direction_ar text;
ALTER TABLE line_stops ADD COLUMN name_ar      text;

-- Langue du compte : sert aux textes que le serveur écrit lui-même (notifications push).
ALTER TABLE users ADD COLUMN locale text NOT NULL DEFAULT 'fr' CHECK (locale IN ('fr', 'ar'));
