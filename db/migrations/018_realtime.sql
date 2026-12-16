-- Temps réel par LISTEN/NOTIFY : PostgreSQL n'émet le message qu'au COMMIT, donc jamais pour une
-- décision annulée, et toutes les instances de l'API le reçoivent.

-- Reprise des envois push : 5 tentatives au plus, de plus en plus espacées. Les 2 premières secondes
-- laissent à l'application ouverte le temps d'accuser réception par WebSocket.
ALTER TABLE notifications ADD COLUMN next_attempt_at timestamptz NOT NULL DEFAULT now() + interval '2 seconds';
UPDATE notifications SET attempts = 5; -- historique antérieur à l'envoi
CREATE INDEX notifications_to_push_idx ON notifications (next_attempt_at) WHERE NOT delivered AND attempts < 5;

CREATE FUNCTION fn_publish_notification() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_notify('notification', json_build_object(
    'id', NEW.id, 'userId', NEW.user_id, 'event', NEW.event, 'payload', NEW.payload,
    'createdAt', NEW.created_at)::text);
  RETURN NULL;
END $$;
CREATE TRIGGER notification_created AFTER INSERT ON notifications
  FOR EACH ROW EXECUTE FUNCTION fn_publish_notification();

-- `version` permet à l'application d'ignorer un message plus ancien que l'état déjà affiché.
CREATE OR REPLACE FUNCTION fn_notify_booking() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  v_driver uuid;
BEGIN
  SELECT driver_id INTO v_driver FROM rides WHERE id = NEW.ride_id;
  INSERT INTO notifications (user_id, event, payload)
  SELECT recipient, 'booking.' || NEW.state,
         jsonb_build_object('bookingId', NEW.id, 'reference', NEW.reference, 'state', NEW.state,
                            'version', NEW.version, 'partySize', NEW.party_size, 'reason', NEW.refusal_reason)
  FROM unnest(CASE
    WHEN NEW.state IN ('pending', 'cancelled') THEN ARRAY[v_driver]
    WHEN NEW.state = 'expired' THEN ARRAY[v_driver, NEW.client_id]
    ELSE ARRAY[NEW.client_id] END) AS recipient;
  RETURN NULL;
END $$;
