-- 011_fn_cancel_booking
CREATE FUNCTION fn_cancel_booking(p_booking uuid, p_command uuid, p_actor uuid)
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
  IF v_b.client_id <> p_actor THEN RETURN jsonb_build_object('ok', false, 'reason', 'forbidden'); END IF;
  IF v_b.state NOT IN ('pending', 'accepted', 'approaching') THEN
    v_res := jsonb_build_object('ok', false, 'reason', 'state_' || v_b.state);
  ELSE
    IF v_b.state IN ('accepted', 'approaching') THEN
      UPDATE rides SET committed_seats = committed_seats - v_b.party_size WHERE id = v_ride.id;
    END IF;
    UPDATE bookings SET state = 'cancelled', version = version + 1 WHERE id = v_b.id;
    v_res := jsonb_build_object('ok', true, 'state', 'cancelled');
  END IF;
  RETURN fn_record_command(p_command, p_actor, 'cancel', v_res);
END $$;
