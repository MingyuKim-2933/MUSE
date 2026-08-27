-- 사용자 차단 · 신고
--
-- 플레이리스트 제목과 닉네임이 다른 사용자에게 공개되므로, 사용자 제작
-- 콘텐츠가 오가는 앱이 된다. App Store 심사 가이드라인 1.2 는 이런 앱에
-- 불쾌한 콘텐츠를 신고하고 사용자를 차단하는 수단을 요구한다.

create table if not exists public.blocks (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  constraint blocks_no_self check (blocker_id <> blocked_id)
);

create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  -- 신고 대상. 사용자 신고면 reported_user_id 만, 플레이리스트 신고면 둘 다 채운다.
  reported_user_id uuid references public.profiles(id) on delete cascade,
  playlist_id uuid references public.playlists(id) on delete cascade,
  reason text not null,
  detail text,
  created_at timestamptz not null default now(),
  constraint reports_has_target check (
    reported_user_id is not null or playlist_id is not null
  ),
  constraint reports_reason_check check (
    reason in ('spam', 'harassment', 'inappropriate', 'impersonation', 'other')
  )
);

create index if not exists idx_blocks_blocker on public.blocks(blocker_id);
create index if not exists idx_reports_created on public.reports(created_at desc);

alter table public.blocks enable row level security;
alter table public.reports enable row level security;

-- 차단: 내가 만든 것만 보고 만들고 지운다.
drop policy if exists "blocks_select" on public.blocks;
create policy "blocks_select" on public.blocks
  for select to authenticated using (blocker_id = auth.uid());

drop policy if exists "blocks_insert" on public.blocks;
create policy "blocks_insert" on public.blocks
  for insert to authenticated with check (blocker_id = auth.uid());

drop policy if exists "blocks_delete" on public.blocks;
create policy "blocks_delete" on public.blocks
  for delete to authenticated using (blocker_id = auth.uid());

-- 신고: 넣기만 하고 다시 읽지 못한다. 처리 결과는 운영자가 본다.
drop policy if exists "reports_insert" on public.reports;
create policy "reports_insert" on public.reports
  for insert to authenticated with check (reporter_id = auth.uid());

-- ── 차단을 열람 정책에 반영 ──────────────────────────────
-- 차단한 상대의 플레이리스트가 둘러보기에 계속 뜨면 차단이 의미가 없다.

create or replace function public.is_blocked(other uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.blocks b
     where (b.blocker_id = auth.uid() and b.blocked_id = other)
        or (b.blocker_id = other and b.blocked_id = auth.uid())
  )
$$;

drop policy if exists "playlists_select" on public.playlists;
create policy "playlists_select" on public.playlists
  for select to authenticated
  using (
    owner_id = auth.uid()
    or (
      not public.is_blocked(owner_id)
      and (
        visibility = 'public'
        or (
          visibility = 'friends'
          and exists (
            select 1 from public.friendships f
             where f.user_id = auth.uid()
               and f.friend_id = playlists.owner_id
               and f.status = 'accepted'
          )
        )
      )
    )
  );

drop policy if exists "now_playing_select" on public.now_playing;
create policy "now_playing_select" on public.now_playing
  for select to authenticated
  using (
    user_id = auth.uid()
    or (
      not public.is_blocked(user_id)
      and exists (
        select 1 from public.friendships f
         where f.user_id = auth.uid() and f.friend_id = now_playing.user_id
      )
    )
  );
