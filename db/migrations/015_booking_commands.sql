-- Toutes les transitions d'une réservation passent par une seule fonction, qui remplace les cinq
-- précédentes et ajoute le refus. Verrouillage : la course d'abord, puis la réservation.
DROP FUNCTION fn_accept_booking(uuid, uuid, uuid);
DROP FUNCTION fn_start_approach(uuid, uuid, uuid);
DROP FUNCTION fn_board_booking(uuid, uuid, uuid);
DROP FUNCTION fn_drop_booking(uuid, uuid, uuid);
DROP FUNCTION fn_cancel_booking(uuid, uuid, uuid);
DROP FUNCTION fn_record_command(uuid, uuid, text, jsonb);

-- Une commande appartient à un auteur, une action et une réservation : un rejeu doit tout retrouver.
ALTER TABLE commands ADD COLUMN booking_id uuid REFERENCES bookings(id);

CREATE FUNCTION fn_booking_command(p_kind text, p_booking uuid, p_command uuid, p_actor uuid)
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
    ELSE RAISE EXCEPTION 'commande inconnue : %', p_kind;
  END CASE;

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
        OR v_ride.capacity_offered - v_ride.committed_seats - v_ride.onboard_seats < v_b.party_size) THEN
    -- BF3-RG02
    UPDATE bookings SET state = 'refused', refusal_reason = 'places_indisponibles', version = version + 1
    WHERE id = p_booking;
    v_res := jsonb_build_object('ok', false, 'reason', 'places_indisponibles');
  ELSE
    UPDATE rides SET
      committed_seats = committed_seats + v_b.party_size * CASE
        WHEN p_kind = 'accept' THEN 1
        WHEN p_kind = 'board' THEN -1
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
