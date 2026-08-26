-- 플레이리스트 공개 범위: 비공개 / 친구 공개 / 전체 공개
--
-- 기존에는 is_public(boolean) 하나로 "전체 공개 or 나만"만 표현했다.
-- 둘러보기를 "공개"와 "친구들의 플레이리스트"로 나누려면 중간 단계가 필요하다.

alter table public.playlists
  add column if not exists visibility text not null default 'private';

-- 기존 데이터 이관: is_public=true 였던 것은 전체 공개로 유지한다.
update public.playlists
   set visibility = case when is_public then 'public' else 'private' end;

alter table public.playlists
  drop constraint if exists playlists_visibility_check;
alter table public.playlists
  add constraint playlists_visibility_check
  check (visibility in ('private', 'friends', 'public'));

-- 기존 RLS 정책이 is_public 을 참조하므로 컬럼을 바꾸기 전에 먼저 내린다.
-- (정책이 남아 있으면 drop column 이 2BP01 로 실패한다)
drop policy if exists "playlists_select" on public.playlists;
drop policy if exists "playlist_songs_select" on public.playlist_songs;

-- is_public 은 스토어에 배포된 구버전 앱이 아직 select 에서 읽고 있다.
-- 컬럼을 지우면 그 앱의 둘러보기가 깨지므로, visibility 에서 파생되는
-- 생성 컬럼으로 남겨 둔다. (앱이 이 컬럼에 쓰기를 하지는 않는다)
alter table public.playlists drop column is_public;
alter table public.playlists
  add column is_public boolean
  generated always as (visibility = 'public') stored;

drop index if exists public.idx_playlists_public;
create index if not exists idx_playlists_visibility
  on public.playlists(visibility, updated_at desc);

-- ── RLS ────────────────────────────────────────────────────
-- 볼 수 있는 조건: 내 것 / 전체 공개 / (친구 공개 && 서로 친구)
-- friendships.status 는 기본값이 'pending' 이므로 수락된 관계만 인정한다.

create policy "playlists_select" on public.playlists
  for select to authenticated
  using (
    owner_id = auth.uid()
    or visibility = 'public'
    or (
      visibility = 'friends'
      and exists (
        select 1 from public.friendships f
         where f.user_id = auth.uid()
           and f.friend_id = playlists.owner_id
           and f.status = 'accepted'
      )
    )
  );

create policy "playlist_songs_select" on public.playlist_songs
  for select to authenticated
  using (
    exists (
      select 1 from public.playlists p
       where p.id = playlist_songs.playlist_id
         and (
           p.owner_id = auth.uid()
           or p.visibility = 'public'
           or (
             p.visibility = 'friends'
             and exists (
               select 1 from public.friendships f
                where f.user_id = auth.uid()
                  and f.friend_id = p.owner_id
                  and f.status = 'accepted'
             )
           )
         )
    )
  );
