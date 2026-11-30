-- Rally 7b: run after rally7_doubles_players.sql. Safe to run again.
-- An empty (NULL) player or server number used to slip past the "must be 0 or 1" checks, because NULL NOT IN (0, 1) is NULL, not true.
do $$
declare d text;
begin
  d := pg_get_functiondef('public.score_point(uuid,int)'::regprocedure);
  if position('p_player is null or' in d) = 0 then
    execute replace(d, 'if p_player not in (0, 1) then', 'if p_player is null or p_player not in (0, 1) then');
  end if;
  d := pg_get_functiondef('public.set_pick(uuid,int,int,int)'::regprocedure);
  if position('p_server is null or' in d) = 0 then
    execute replace(d, 'if p_server not in (0, 1) or p_receiver not in (0, 1) then', 'if p_server is null or p_receiver is null or p_game is null or p_server not in (0, 1) or p_receiver not in (0, 1) then');
  end if;
end $$;
