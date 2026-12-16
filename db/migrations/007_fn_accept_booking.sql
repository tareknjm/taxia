-- 007_fn_accept_booking
CREATE FUNCTION fn_accept_booking(p_booking uuid, p_command uuid, p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_ride_id uuid; v_ride rides%ROWTYPE; v_b bookings%ROWTYPE; v_res jsonb; v_free int;
BEGIN
  -- Rejeu : même commande ⇒ même résultat
  SELECT result INTO v_res FROM commands WHERE id = p_command;
  IF FOUND THEN RETURN v_res; END IF;

  SELECT ride_id INTO v_ride_id FROM bookings WHERE id = p_booking;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'reason', 'not_found'); END IF;

  SELECT * INTO v_ride FROM rides WHERE id = v_ride_id FOR UPDATE;      -- course d'abord
  SELECT * INTO v_b FROM bookings WHERE id = p_booking FOR UPDATE;      -- puis réservation

  -- Un rejeu concurrent a pu enregistrer la commande pendant l'attente du verrou
  SELECT result INTO v_res FROM commands WHERE id = p_command;
  IF FOUND THEN RETURN v_res; END IF;

  IF v_ride.driver_id <> p_actor THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'forbidden');
  END IF;

  IF v_b.state <> 'pending' THEN
    v_res := jsonb_build_object('ok', false, 'reason', 'state_' || v_b.state);
  ELSIF v_b.expires_at <= now() THEN
    UPDATE bookings SET state = 'expired', version = version + 1 WHERE id = v_b.id;
    v_res := jsonb_build_object('ok', false, 'reason', 'expired');
  ELSE
    v_free := v_ride.capacity_offered - v_ride.committed_seats - v_ride.onboard_seats;
    IF v_ride.state <> 'open' OR v_free < v_b.party_size THEN
      UPDATE bookings SET state = 'refused', refusal_reason = 'places_indisponibles',
             version = version + 1 WHERE id = v_b.id;
      v_res := jsonb_build_object('ok', false, 'reason', 'places_indisponibles');
    ELSE
      UPDATE rides SET committed_seats = committed_seats + v_b.party_size WHERE id = v_ride.id;
      UPDATE bookings SET state = 'accepted', version = version + 1 WHERE id = v_b.id;
      v_res := jsonb_build_object('ok', true, 'state', 'accepted');
    END IF;
  END IF;
  RETURN fn_record_command(p_command, p_actor, 'accept', v_res);
END $$;

-- Passage accepted → approaching (aucun changement de places)
