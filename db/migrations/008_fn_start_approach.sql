-- 008_fn_start_approach
CREATE FUNCTION fn_start_approach(p_booking uuid, p_command uuid, p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_ride_id uuid; v_ride rides%ROWTYPE; v_b bookings%ROWTYPE; v_res jsonb;
BEGIN
  SELECT result INTO v_res FROM commands WHERE id = p_command;
  IF FOUND THEN RETURN v_res; END IF;
  SELECT ride_id INTO v_ride_id FROM bookings WHERE id = p_booking;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'reason', 'not_found'); END IF;
  SELECT * INTO v_ride FROM rides WHERE id = v_ride_id FOR UPDATE;
  SELECT * INTO v_b FROM bookings WHERE id = p_booking FOR UPDATE;
  SELECT result INTO v_res FROM commands WHERE id = p_command;
  IF FOUND THEN RETURN v_res; END IF;
  IF v_ride.driver_id <> p_actor THEN RETURN jsonb_build_object('ok', false, 'reason', 'forbidden'); END IF;
  IF v_b.state <> 'accepted' THEN
    v_res := jsonb_build_object('ok', false, 'reason', 'state_' || v_b.state);
  ELSE
    UPDATE bookings SET state = 'approaching', version = version + 1 WHERE id = v_b.id;
    v_res := jsonb_build_object('ok', true, 'state', 'approaching');
  END IF;
  RETURN fn_record_command(p_command, p_actor, 'approach', v_res);
END $$;

-- Montée : places engagées → à bord, solde libre inchangé (BF4-US03). Acteur : chauffeur.
