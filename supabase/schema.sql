-- Run once in the Supabase SQL Editor.
-- Enable Anonymous Sign-Ins in Authentication > Providers before using guest mode.

create extension if not exists pgcrypto with schema extensions;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null,
  elo_rating integer not null default 1000 check (elo_rating >= 0),
  wins integer not null default 0 check (wins >= 0),
  losses integer not null default 0 check (losses >= 0),
  created_at timestamptz not null default now()
);

create unique index if not exists profiles_username_ci_unique
  on public.profiles (lower(username));

create table if not exists public.games (
  id uuid primary key default gen_random_uuid(),
  code char(4) not null unique check (code ~ '^[0-9]{4}$'),
  white_player_id uuid not null references public.profiles(id),
  black_player_id uuid references public.profiles(id),
  status text not null default 'waiting'
    check (status in ('waiting', 'playing', 'finished')),
  current_turn text not null default 'white'
    check (current_turn in ('white', 'black')),
  board_state jsonb not null,
  dice jsonb not null default '[]'::jsonb,
  turn_deadline timestamptz,
  turn_duration_sec integer not null default 60
    check (turn_duration_sec in (30, 60, 90)),
  winner_id uuid references public.profiles(id),
  win_reason text check (win_reason in ('rules', 'timeout')),
  created_at timestamptz not null default now(),
  constraint games_distinct_players check (
    black_player_id is null or black_player_id <> white_player_id
  ),
  constraint games_finished_fields check (
    (status = 'finished' and winner_id is not null and win_reason is not null)
    or
    (status <> 'finished' and winner_id is null and win_reason is null)
  )
);

create index if not exists games_waiting_code_idx
  on public.games (code) where status = 'waiting';
create index if not exists games_player_status_idx
  on public.games (white_player_id, black_player_id, status);

alter table public.profiles enable row level security;
alter table public.games enable row level security;

drop policy if exists "profiles are publicly readable" on public.profiles;
create policy "profiles are publicly readable"
  on public.profiles for select using (true);

drop policy if exists "participants can read their games" on public.games;
create policy "participants can read their games"
  on public.games for select to authenticated
  using (auth.uid() = white_player_id or auth.uid() = black_player_id);

revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to anon, authenticated;
revoke all on public.games from anon, authenticated;
grant select on public.games to authenticated;

create or replace function public.create_profile_for_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  requested_username text;
  safe_username text;
begin
  requested_username := nullif(btrim(new.raw_user_meta_data ->> 'username'), '');
  if requested_username is null then
    safe_username := 'Игрок_' || substr(replace(new.id::text, '-', ''), 1, 8);
  elsif char_length(requested_username) < 3
     or char_length(requested_username) > 20
     or requested_username !~ '^[[:alnum:]_-]+$' then
    raise exception 'Username must be 3-20 letters, digits, underscores or hyphens';
  elsif exists (
    select 1 from public.profiles p
    where lower(p.username) = lower(requested_username)
  ) then
    raise exception 'Username is already taken';
  else
    safe_username := requested_username;
  end if;

  insert into public.profiles (id, username)
  values (new.id, safe_username)
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_profile on auth.users;
create trigger on_auth_user_created_profile
  after insert on auth.users
  for each row execute function public.create_profile_for_auth_user();

insert into public.profiles (id, username)
select
  u.id,
  'Игрок_' || substr(replace(u.id::text, '-', ''), 1, 12)
from auth.users u
on conflict (id) do nothing;

create or replace function public.update_my_username(p_username text)
returns public.profiles
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  normalized_username text := btrim(p_username);
  updated_profile public.profiles;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;
  if char_length(normalized_username) < 3
     or char_length(normalized_username) > 20
     or normalized_username !~ '^[[:alnum:]_-]+$' then
    raise exception 'Username must be 3-20 letters, digits, underscores or hyphens';
  end if;

  update public.profiles
  set username = normalized_username
  where id = auth.uid()
  returning * into updated_profile;

  if not found then
    raise exception 'Profile not found';
  end if;
  return updated_profile;
end;
$$;

create or replace function public.create_game(
  p_board_state jsonb,
  p_turn_duration_sec integer default 60
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth, extensions, pg_temp
as $$
declare
  new_game public.games;
  candidate_code text;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;
  if p_turn_duration_sec not in (30, 60, 90) then
    raise exception 'Turn duration must be 30, 60 or 90 seconds';
  end if;
  if p_board_state is null or jsonb_typeof(p_board_state) <> 'object' then
    raise exception 'Initial board state must be a JSON object';
  end if;

  loop
    candidate_code := lpad((floor(random() * 10000))::integer::text, 4, '0');
    begin
      insert into public.games (
        code, white_player_id, status, current_turn, board_state,
        dice, turn_duration_sec
      )
      values (
        candidate_code, auth.uid(), 'waiting', 'white', p_board_state,
        '[]'::jsonb, p_turn_duration_sec
      )
      returning * into new_game;
      exit;
    exception when unique_violation then
      if exists (select 1 from public.games where code = candidate_code) then
        continue;
      end if;
      raise;
    end;
  end loop;
  return to_jsonb(new_game);
end;
$$;

create or replace function public.join_game(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  joined_game public.games;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;
  if p_code !~ '^[0-9]{4}$' then
    raise exception 'Room code must contain four digits';
  end if;

  select * into joined_game
  from public.games
  where code = p_code and status = 'waiting'
  for update;
  if not found then
    raise exception 'Waiting room not found';
  end if;
  if joined_game.white_player_id = auth.uid() then
    raise exception 'You cannot join your own room';
  end if;
  if not exists (select 1 from public.profiles where id = auth.uid()) then
    raise exception 'Player profile not found';
  end if;

  update public.games
  set black_player_id = auth.uid(),
      status = 'playing',
      turn_deadline = now() + make_interval(secs => turn_duration_sec)
  where id = joined_game.id
  returning * into joined_game;
  return to_jsonb(joined_game);
end;
$$;

create or replace function public.finish_game_and_update_elo(
  p_game_id uuid,
  p_winner_id uuid,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  target_game public.games;
  white_rating integer;
  black_rating integer;
  white_expected double precision;
  black_expected double precision;
  white_delta integer;
  black_delta integer;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;
  if p_reason not in ('rules', 'timeout') then
    raise exception 'Invalid win reason';
  end if;

  select * into target_game
  from public.games
  where id = p_game_id
  for update;
  if not found or target_game.status <> 'playing' then
    raise exception 'Game is not active';
  end if;
  if auth.uid() not in (target_game.white_player_id, target_game.black_player_id) then
    raise exception 'Only a participant can finish this game';
  end if;
  if p_winner_id is null
     or p_winner_id not in (target_game.white_player_id, target_game.black_player_id) then
    raise exception 'Winner must be a player in this game';
  end if;

  if p_reason = 'timeout' then
    if target_game.turn_deadline is null or now() <= target_game.turn_deadline then
      raise exception 'Turn deadline has not expired';
    end if;
    if p_winner_id = (case target_game.current_turn
      when 'white' then target_game.white_player_id
      else target_game.black_player_id
    end) then
      raise exception 'The player whose turn expired cannot win by timeout';
    end if;
  elsif auth.uid() <> p_winner_id then
    raise exception 'Only the winning player can claim a rules victory';
  end if;

  select elo_rating into white_rating
  from public.profiles where id = target_game.white_player_id for update;
  select elo_rating into black_rating
  from public.profiles where id = target_game.black_player_id for update;

  white_expected := 1.0 / (1.0 + power(10.0, (black_rating - white_rating) / 400.0));
  black_expected := 1.0 - white_expected;
  if p_winner_id = target_game.white_player_id then
    white_delta := round(32 * (1 - white_expected));
    black_delta := round(32 * (0 - black_expected));
  else
    white_delta := round(32 * (0 - white_expected));
    black_delta := round(32 * (1 - black_expected));
  end if;

  update public.profiles
  set elo_rating = greatest(0, elo_rating + white_delta),
      wins = wins + case when id = p_winner_id then 1 else 0 end,
      losses = losses + case when id <> p_winner_id then 1 else 0 end
  where id = target_game.white_player_id;
  update public.profiles
  set elo_rating = greatest(0, elo_rating + black_delta),
      wins = wins + case when id = p_winner_id then 1 else 0 end,
      losses = losses + case when id <> p_winner_id then 1 else 0 end
  where id = target_game.black_player_id;

  update public.games
  set status = 'finished',
      winner_id = p_winner_id,
      win_reason = p_reason,
      turn_deadline = null
  where id = target_game.id
  returning * into target_game;

  return jsonb_build_object(
    'game', to_jsonb(target_game),
    'white_rating', (select elo_rating from public.profiles where id = target_game.white_player_id),
    'black_rating', (select elo_rating from public.profiles where id = target_game.black_player_id)
  );
end;
$$;

create or replace function public.submit_game_state(
  p_game_id uuid,
  p_board_state jsonb,
  p_dice jsonb,
  p_next_turn text,
  p_winner_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  target_game public.games;
  next_deadline timestamptz;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;
  if jsonb_typeof(p_board_state) <> 'object'
     or jsonb_typeof(p_dice) <> 'array'
     or p_next_turn not in ('white', 'black') then
    raise exception 'Invalid game state payload';
  end if;

  select * into target_game
  from public.games
  where id = p_game_id
  for update;
  if not found or target_game.status <> 'playing' then
    raise exception 'Game is not active';
  end if;
  if auth.uid() <> (case target_game.current_turn
    when 'white' then target_game.white_player_id
    else target_game.black_player_id
  end) then
    raise exception 'It is not your turn';
  end if;
  if target_game.turn_deadline is not null and now() > target_game.turn_deadline then
    raise exception 'Turn deadline has expired';
  end if;
  if p_next_turn not in (target_game.current_turn,
      case target_game.current_turn when 'white' then 'black' else 'white' end) then
    raise exception 'Invalid next turn';
  end if;
  if p_winner_id is not null and p_winner_id <> auth.uid() then
    raise exception 'Only the current player can submit a rules victory';
  end if;

  next_deadline := case
    when p_next_turn <> target_game.current_turn
      then now() + make_interval(secs => target_game.turn_duration_sec)
    else target_game.turn_deadline
  end;
  update public.games
  set board_state = p_board_state,
      dice = p_dice,
      current_turn = p_next_turn,
      turn_deadline = next_deadline
  where id = target_game.id
  returning * into target_game;

  if p_winner_id is not null then
    return public.finish_game_and_update_elo(p_game_id, p_winner_id, 'rules');
  end if;
  return to_jsonb(target_game);
end;
$$;

revoke all on function public.update_my_username(text) from public, anon;
revoke all on function public.create_game(jsonb, integer) from public, anon;
revoke all on function public.join_game(text) from public, anon;
revoke all on function public.finish_game_and_update_elo(uuid, uuid, text) from public, anon;
revoke all on function public.submit_game_state(uuid, jsonb, jsonb, text, uuid) from public, anon;
grant execute on function public.update_my_username(text) to authenticated;
grant execute on function public.create_game(jsonb, integer) to authenticated;
grant execute on function public.join_game(text) to authenticated;
grant execute on function public.finish_game_and_update_elo(uuid, uuid, text) to authenticated;
grant execute on function public.submit_game_state(uuid, jsonb, jsonb, text, uuid) to authenticated;

do $$
begin
  alter publication supabase_realtime add table public.games;
exception
  when duplicate_object then null;
  when undefined_object then
    raise notice 'supabase_realtime publication is unavailable; enable Realtime for public.games in the dashboard';
end;
$$;
