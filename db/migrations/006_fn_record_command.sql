-- 006_fn_record_command
CREATE FUNCTION fn_record_command(p_command uuid, p_actor uuid, p_kind text, p_result jsonb)
RETURNS jsonb LANGUAGE sql AS $$
  INSERT INTO commands (id, actor_id, kind, result) VALUES (p_command, p_actor, p_kind, p_result)
  RETURNING result;
$$;

-- Verrouille course puis réservation ; renvoie les deux lignes dans un record.
-- BF3-US02 / BF3-RG01 / BF3-RG02 / BF3-RG03 / BF3-US04
