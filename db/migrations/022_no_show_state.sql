-- Passager absent au point de montée. Seul dans son fichier : PostgreSQL n'autorise l'usage d'une
-- nouvelle valeur d'énumération qu'après la validation de la transaction qui l'ajoute.
ALTER TYPE booking_state ADD VALUE 'no_show';
