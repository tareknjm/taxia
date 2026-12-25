-- Règles intra-ville : le taxi tourne toute la journée, prend des passagers dans la rue, attend un client
-- qui ne vient pas, et repart dans l'autre sens au terminus. Voir docs/TRAJETS.md.

-- ───────────── Passagers pris dans la rue ─────────────
-- Ils occupent des places comme les autres : la garantie de zéro dépassement les compte aussi (BF3-RG01).
ALTER TABLE rides
  ADD COLUMN walk_in_seats smallint NOT NULL DEFAULT 0 CHECK (walk_in_seats >= 0),
  DROP CONSTRAINT ride_capacity_never_exceeded,
  ADD CONSTRAINT ride_capacity_never_exceeded
    CHECK (committed_seats + onboard_seats + walk_in_seats <= capacity_offered);

-- ───────────── Demi-tour ─────────────
-- La course de retour garde la trace de l'aller : un double appui retrouve la même course.
ALTER TABLE rides ADD COLUMN previous_ride_id uuid UNIQUE REFERENCES rides(id);

-- Ligne publiée du sens inverse : même ville, même nom, et ses deux bouts sont ceux de l'aller, échangés.
CREATE FUNCTION fn_return_line(p_line uuid) RETURNS uuid LANGUAGE sql STABLE AS $$
  SELECT o.id
  FROM lines l
  JOIN lines o ON o.city_id = l.city_id AND o.label = l.label AND o.direction <> l.direction AND o.published
  CROSS JOIN LATERAL (SELECT
    ST_Distance(ST_EndPoint(l.geom)::geography, ST_StartPoint(o.geom)::geography) AS here,
    ST_Distance(ST_StartPoint(l.geom)::geography, ST_EndPoint(o.geom)::geography) AS there) d
  WHERE l.id = p_line AND d.here <= 500 AND d.there <= 500
  ORDER BY d.here + d.there, o.id
  LIMIT 1;
$$;

-- ───────────── Arrivée au point de montée ─────────────
-- Constatée par le serveur d'après la position du taxi, jamais déclarée par le chauffeur.
ALTER TABLE bookings ADD COLUMN arrived_at timestamptz;

-- Annulée par le client : le chauffeur est prévenu. Annulée par le chauffeur (motif rempli) : le client l'est.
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
    WHEN NEW.state = 'pending' OR (NEW.state = 'cancelled' AND NEW.refusal_reason IS NULL) THEN ARRAY[v_driver]
    WHEN NEW.state = 'expired' THEN ARRAY[v_driver, NEW.client_id]
    ELSE ARRAY[NEW.client_id] END) AS recipient;
  RETURN NULL;
END $$;

CREATE FUNCTION fn_notify_arrival() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO notifications (user_id, event, payload)
  VALUES (NEW.client_id, 'booking.arrived',
          jsonb_build_object('bookingId', NEW.id, 'reference', NEW.reference, 'state', NEW.state,
                             'version', NEW.version, 'partySize', NEW.party_size));
  RETURN NULL;
END $$;
CREATE TRIGGER booking_taxi_arrived AFTER UPDATE OF arrived_at ON bookings
  FOR EACH ROW WHEN (OLD.arrived_at IS NULL AND NEW.arrived_at IS NOT NULL) EXECUTE FUNCTION fn_notify_arrival();

-- ───────────── Commandes : passager absent, annulation par le chauffeur ─────────────
DROP FUNCTION fn_booking_command(text, uuid, uuid, uuid);
CREATE FUNCTION fn_booking_command(p_kind text, p_booking uuid, p_command uuid, p_actor uuid,
                                   p_reason text DEFAULT NULL, p_wait_s double precision DEFAULT 120)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_ride_id uuid;
  v_ride    rides%ROWTYPE;
  v_b       bookings%ROWTYPE;
  v_cmd     commands%ROWTYPE;
  v_from    booking_state[];
  v_to      booking_state;
  v_reason  text;
  v_res     jsonb;
BEGIN
  CASE p_kind
    WHEN 'accept'   THEN v_from := '{pending}';                      v_to := 'accepted';
    WHEN 'refuse'   THEN v_from := '{pending}';                      v_to := 'refused'; v_reason := 'refus_chauffeur';
    WHEN 'approach' THEN v_from := '{accepted}';                     v_to := 'approaching';
    WHEN 'board'    THEN v_from := '{approaching}';                  v_to := 'on_board';
    WHEN 'drop'     THEN v_from := '{on_board}';                     v_to := 'dropped';
    WHEN 'cancel'   THEN v_from := '{pending,accepted,approaching}'; v_to := 'cancelled';
    WHEN 'no_show'  THEN v_from := '{accepted,approaching}';         v_to := 'no_show'; v_reason := 'passager_absent';
    WHEN 'abandon'  THEN v_from := '{accepted,approaching}';         v_to := 'cancelled'; v_reason := p_reason;
    ELSE RAISE EXCEPTION 'commande inconnue : %', p_kind;
  END CASE;
  IF p_kind = 'abandon' AND p_reason IS NULL THEN
    RAISE EXCEPTION 'annulation du chauffeur sans motif';
  END IF;

  SELECT ride_id INTO v_ride_id FROM bookings WHERE id = p_booking;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'reason', 'not_found'); END IF;
  SELECT * INTO v_ride FROM rides    WHERE id = v_ride_id FOR UPDATE;
  SELECT * INTO v_b    FROM bookings WHERE id = p_booking FOR UPDATE;

  IF p_actor <> (CASE WHEN p_kind = 'cancel' THEN v_b.client_id ELSE v_ride.driver_id END) THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'forbidden');
  END IF;

  -- BF3-RG03 : même commande ⇒ même résultat
  SELECT * INTO v_cmd FROM commands WHERE id = p_command;
  IF FOUND THEN
    IF (v_cmd.actor_id, v_cmd.kind, v_cmd.booking_id) IS DISTINCT FROM (p_actor, p_kind, p_booking) THEN
      RETURN jsonb_build_object('ok', false, 'reason', 'command_reused');
    END IF;
    RETURN v_cmd.result;
  END IF;

  -- BF3-US04 : l'échéance est relue après l'attente du verrou, même si le balayage n'est pas passé
  IF v_b.state = 'pending' AND v_b.expires_at <= clock_timestamp() THEN
    UPDATE bookings SET state = 'expired', version = version + 1 WHERE id = p_booking;
    v_b.state := 'expired';
  END IF;

  IF v_b.state <> ALL (v_from) THEN
    v_res := jsonb_build_object('ok', false, 'reason',
      CASE WHEN v_b.state = 'expired' THEN 'expired' ELSE 'state_' || v_b.state END);
  ELSIF p_kind = 'accept' AND (v_ride.state <> 'open'
        OR v_ride.capacity_offered - v_ride.committed_seats - v_ride.onboard_seats - v_ride.walk_in_seats
           < v_b.party_size) THEN
    -- BF3-RG02
    UPDATE bookings SET state = 'refused', refusal_reason = 'places_indisponibles', version = version + 1
    WHERE id = p_booking;
    v_res := jsonb_build_object('ok', false, 'reason', 'places_indisponibles');
  ELSIF p_kind = 'no_show' AND v_b.arrived_at IS NULL THEN
    v_res := jsonb_build_object('ok', false, 'reason', 'taxi_not_arrived');
  ELSIF p_kind = 'no_show' AND v_b.arrived_at + make_interval(secs => p_wait_s) > clock_timestamp() THEN
    v_res := jsonb_build_object('ok', false, 'reason', 'wait_not_over');
  ELSE
    UPDATE rides SET
      committed_seats = committed_seats + v_b.party_size * CASE
        WHEN p_kind = 'accept' THEN 1
        WHEN p_kind IN ('board', 'no_show', 'abandon') THEN -1
        WHEN p_kind = 'cancel' AND v_b.state <> 'pending' THEN -1
        ELSE 0 END,
      onboard_seats = onboard_seats + v_b.party_size * CASE p_kind WHEN 'board' THEN 1 WHEN 'drop' THEN -1 ELSE 0 END
    WHERE id = v_ride_id;
    UPDATE bookings SET state = v_to, refusal_reason = v_reason, version = version + 1 WHERE id = p_booking;
    v_res := jsonb_build_object('ok', true, 'state', v_to);
  END IF;

  INSERT INTO commands (id, actor_id, kind, booking_id, result)
  VALUES (p_command, p_actor, p_kind, p_booking, v_res);
  RETURN v_res;
END $$;
