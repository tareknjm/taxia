-- Chaque changement d'état écrit sa notification dans la même transaction : si l'envoi push échoue,
-- ni la décision ni le message ne sont perdus (T11). L'envoi lui-même relève de BF4.
CREATE FUNCTION fn_notify_booking() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  v_driver uuid;
BEGIN
  SELECT driver_id INTO v_driver FROM rides WHERE id = NEW.ride_id;
  INSERT INTO notifications (user_id, event, payload)
  SELECT recipient, 'booking.' || NEW.state,
         jsonb_build_object('bookingId', NEW.id, 'reference', NEW.reference,
                            'partySize', NEW.party_size, 'reason', NEW.refusal_reason)
  FROM unnest(CASE
    WHEN NEW.state IN ('pending', 'cancelled') THEN ARRAY[v_driver]
    WHEN NEW.state = 'expired' THEN ARRAY[v_driver, NEW.client_id]
    ELSE ARRAY[NEW.client_id] END) AS recipient;
  RETURN NULL;
END $$;

CREATE TRIGGER booking_created AFTER INSERT ON bookings
  FOR EACH ROW EXECUTE FUNCTION fn_notify_booking();
CREATE TRIGGER booking_state_changed AFTER UPDATE OF state ON bookings
  FOR EACH ROW WHEN (OLD.state IS DISTINCT FROM NEW.state) EXECUTE FUNCTION fn_notify_booking();

CREATE INDEX notifications_user_idx ON notifications (user_id, created_at DESC);
