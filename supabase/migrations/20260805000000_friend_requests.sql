-- 친구 요청/수락 도입
-- Supabase 대시보드 > SQL Editor 에서 실행할 것.
-- (함수는 붙여넣기 사고를 피하려고 $$ 대신 작은따옴표 본문 사용)

-- ── 1. friendships에 상태 추가 ───────────────────────────
-- 기존 행은 accepted로 유지하고, 이후 새 행의 기본값은 pending
alter table public.friendships add column status text not null default 'accepted';
alter table public.friendships alter column status set default 'pending';
alter table public.friendships
  add constraint friendships_status_check check (status in ('pending', 'accepted'));

-- ── 2. 감상 기록: "수락된" 친구에게만 공개로 강화 ─────────
drop policy if exists "now_playing_select" on public.now_playing;

create policy "now_playing_select" on public.now_playing
  for select to authenticated
  using (
    user_id = auth.uid()
    or exists (
      select 1 from public.friendships f
      where f.user_id = auth.uid() and f.friend_id = now_playing.user_id
        and f.status = 'accepted'
    )
  );

-- ── 3. 쓰기 정책: 요청은 pending으로만 생성, 수락은 RPC로만 ──
drop policy if exists "friendships_insert" on public.friendships;
create policy "friendships_insert" on public.friendships
  for insert to authenticated
  with check (auth.uid() = user_id and status = 'pending');

-- 받은 요청 거절(또는 나를 향한 관계 끊기)도 가능하게
drop policy if exists "friendships_delete" on public.friendships;
create policy "friendships_delete" on public.friendships
  for delete to authenticated
  using (auth.uid() = user_id or auth.uid() = friend_id);

-- ── 4. 수락: 요청을 accepted로 바꾸고 역방향 관계도 생성 ───
create or replace function public.accept_friend_request(requester uuid)
returns void
language plpgsql
security definer
set search_path = public
as '
begin
  update public.friendships
     set status = ''accepted''
   where user_id = requester
     and friend_id = auth.uid()
     and status = ''pending'';

  if not found then
    return; -- 요청이 없으면 아무것도 하지 않음
  end if;

  insert into public.friendships (user_id, friend_id, status)
  values (auth.uid(), requester, ''accepted'')
  on conflict (user_id, friend_id) do update set status = ''accepted'';
end;
';

revoke execute on function public.accept_friend_request(uuid) from anon;
grant execute on function public.accept_friend_request(uuid) to authenticated;
