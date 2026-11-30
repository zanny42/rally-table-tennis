-- Rally 7: all four doubles players. Run after rally6_delete.sql. Safe to run again.
-- A doubles match now links the second player of each pair to their account too (a2_user, b2_user),
-- so with "Me and the players" every club member on court can keep score, and any of them can delete
-- the finished match. Singles matches leave both columns empty.

alter table public.live_matches add column if not exists a2_user uuid references auth.users(id) on delete set null;
alter table public.live_matches add column if not exists b2_user uuid references auth.users(id) on delete set null;
create index if not exists live_matches_a2_user_idx on public.live_matches (a2_user);
create index if not exists live_matches_b2_user_idx on public.live_matches (b2_user);

do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'live_matches_users2') then
    alter table public.live_matches add constraint live_matches_users2 check (kind = 'doubles' or (a2_user is null and b2_user is null));
  end if;
end $$;

create or replace function public.rally_can_score(m public.live_matches) returns boolean
language sql stable security definer set search_path = public as $$
  -- coalesce: an empty player slot (a guest) must mean "no", never NULL, or the score_point check lets anyone through
  select coalesce(auth.uid() is not null and (
    auth.uid() = m.owner
    or m.keepers = 'club'
    or (m.keepers = 'players' and auth.uid() = any (array_remove(array[m.a_user, m.b_user, m.a2_user, m.b2_user], null)))
    or (m.keepers = 'tournament' and m.tournament_id is not null and public.rally_is_tkeeper(m.tournament_id))
    or exists (select 1 from public.match_keepers k where k.match_id = m.id and k.user_id = auth.uid())
  ), false)
$$;
revoke all on function public.rally_can_score(public.live_matches) from public, anon, authenticated;

create or replace function public.rally_can_delete_result(rid text, rby text) returns boolean
language sql stable security definer set search_path = public as $$
  select (select auth.uid()) is not null and (
    rby = (select auth.uid())::text
    or public.rally_is_admin()
    or exists (select 1 from public.live_matches lm where lm.id::text = rid and lm.tournament_id is null
               and (select auth.uid()) in (lm.owner, lm.a_user, lm.b_user, lm.a2_user, lm.b2_user))
  )
$$;
revoke all on function public.rally_can_delete_result(text, text) from public, anon;
grant execute on function public.rally_can_delete_result(text, text) to authenticated;

drop policy if exists "owner removes match" on public.live_matches;
create policy "owner removes match" on public.live_matches for delete to authenticated
  using (owner = (select auth.uid())
    or (tournament_id is not null and games = array['']::text[] and public.rally_is_tkeeper(tournament_id))
    or (tournament_id is null and (public.rally_is_admin() or (status = 'done' and (select auth.uid()) in (a_user, b_user, a2_user, b2_user)))));
