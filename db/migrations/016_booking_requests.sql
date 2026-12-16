-- Référence lisible, communiquée au client (BF3-US01)
CREATE SEQUENCE booking_reference_seq START 100000;
ALTER TABLE bookings ADD COLUMN reference text NOT NULL UNIQUE
  DEFAULT 'GT-' || nextval('booking_reference_seq');

-- Un client n'a qu'une réservation en cours : il ne peut pas bloquer des places dans plusieurs taxis.
CREATE UNIQUE INDEX one_active_booking_per_client ON bookings (client_id)
  WHERE state IN ('pending', 'accepted', 'approaching', 'on_board');
