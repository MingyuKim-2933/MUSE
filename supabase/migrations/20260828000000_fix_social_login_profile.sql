-- 소셜 로그인 사용자의 닉네임이 기본값에서 바뀌지 않던 문제를 고친다.
--
-- 증상: 카카오로 가입한 계정이 전부 '듣는중 유저'로 남았다.
--
-- 원인이 세 겹이었다.
--   1) 트리거가 raw_user_meta_data->>'nickname' 만 보는데, 카카오 OIDC 는
--      그 키를 쓰지 않고 name / preferred_username 으로 이름을 준다.
--   2) 운영 DB 의 트리거가 구버전이라 기본값이 '듣는중 유저' 였고,
--      provider 도 항상 'email' 로 박혔다.
--   3) profiles 에 INSERT 정책이 없었다. 앱의 upsert 는
--      INSERT ... ON CONFLICT DO UPDATE 로 나가므로 INSERT 권한이 먼저
--      필요한데, 정책이 없어 통째로 거부됐다. 앱은 그 실패를 삼키고 있었다.

-- ── 1. INSERT 정책 ─────────────────────────────────────
-- 트리거(security definer)가 이미 프로필을 만들지만, 앱이 upsert 로 자기
-- 프로필을 덮어쓸 수 있어야 한다. 자기 행에 대해서만 허용한다.
drop policy if exists "profiles_insert" on public.profiles;
create policy "profiles_insert" on public.profiles
  for insert with check (auth.uid() = id);

-- ── 2. 트리거 재정의 ───────────────────────────────────
-- 소셜 제공자가 넣어주는 여러 키를 순서대로 본다. 다만 카카오의 name 은
-- 실명인 경우가 많아 닉네임으로 그대로 쓰지 않는다. 실명이 친구에게
-- 공개되면 안 되므로, 소셜 가입은 앱에서 닉네임을 직접 정하게 하고
-- 여기서는 중립적인 기본값만 넣는다.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  meta_nickname text;
  resolved_provider text;
begin
  meta_nickname := nullif(trim(new.raw_user_meta_data->>'nickname'), '');

  resolved_provider := coalesce(
    nullif(new.raw_app_meta_data->>'provider', ''),   -- 소셜 로그인은 여기에 들어온다
    nullif(new.raw_user_meta_data->>'provider', ''),
    'email'
  );

  insert into public.profiles (id, nickname, provider)
  values (
    new.id,
    coalesce(meta_nickname, 'MUSE 유저'),
    resolved_provider
  );
  return new;
end;
$$;

-- ── 3. 기존 계정 정리 ──────────────────────────────────
-- provider 가 실제 로그인 수단과 다르게 기록된 행을 바로잡는다.
-- 닉네임은 사용자가 직접 정해야 하므로 건드리지 않는다.
update public.profiles p
set provider = u.raw_app_meta_data->>'provider'
from auth.users u
where u.id = p.id
  and coalesce(nullif(u.raw_app_meta_data->>'provider', ''), 'email') <> p.provider;

-- ── 4. 닉네임 설정 여부 판별용 ─────────────────────────
-- 앱이 "아직 닉네임을 정하지 않은 사용자"를 구분할 수 있어야 온보딩에서
-- 설정 화면으로 보낼 수 있다. 과거 기본값들도 함께 인식한다.
create or replace function public.needs_nickname(uid uuid)
returns boolean
language sql
stable
security definer set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = uid
      and (nickname is null
           or trim(nickname) = ''
           or nickname in ('MUSE 유저', '듣는중 유저', '카카오 사용자', '네이버 사용자'))
  );
$$;
