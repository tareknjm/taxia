-- 009_fn_board_booking
CREATE FUNCTION fn_board_booking(p_booking uuid, p_command uuid, p_actor uuid)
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
  IF v_b.state <> 'approaching' THEN
    v_res := jsonb_build_object('ok', false, 'reason', 'state_' || v_b.state);
  ELSE
    UPDATE rides SET committed_seats = committed_seats - v_b.party_size,
                     onboard_seats   = onboard_seats   + v_b.party_size WHERE id = v_ride.id;
    UPDATE bookings SET state = 'on_board', version = version + 1 WHERE id = v_b.id;
    v_res := jsonb_build_object('ok', true, 'state', 'on_board');
  END IF;
  RETURN fn_record_command(p_command, p_actor, 'board', v_res);
END $$;

-- Dépose : libère exactement party_size places, une seule fois (BF4-US04, T08)
