-- App Store / Play 심사용 데모 계정 시드
--
-- 리뷰어가 로그인했을 때 빈 화면이 아니라 실제 사용 모습을 보도록
-- 친구·감상 기록·플레이리스트를 채운다.
--
-- 선행 조건: Supabase 대시보드 > Authentication > Users 에서
--            alsrb3128@gmail.com 계정을 먼저 만들어 둘 것 (Auto Confirm 체크).
--
-- 이 스크립트는 여러 번 실행해도 안전하다(멱등).

do $$
declare
  reviewer uuid;
  f1 uuid; f2 uuid; f3 uuid;
  p1 uuid; p2 uuid; p3 uuid;
begin
  select id into reviewer from auth.users where email = 'alsrb3128@gmail.com';
  if reviewer is null then
    raise exception '먼저 Authentication > Users 에서 alsrb3128@gmail.com 을 생성하세요';
  end if;

  -- 리뷰어 프로필
  insert into public.profiles (id, nickname, provider, avatar_emoji)
  values (reviewer, '리뷰어', 'email', '🎧')
  on conflict (id) do update set nickname = '리뷰어', avatar_emoji = '🎧';

  -- 데모용 친구 3명. 새 계정을 만들지 않고 기존 테스트 계정을 재활용한다.
  -- (profiles.id 가 auth.users 를 참조해 임의 삽입이 불가능하다)
  select id into f1 from public.profiles where nickname in ('testuser','지우') limit 1;
  select id into f2 from public.profiles where nickname in ('ming9','민준')   limit 1;
  select id into f3 from public.profiles where nickname in ('test01','서연')  limit 1;

  if f1 is null or f2 is null or f3 is null then
    raise exception '재활용할 테스트 계정이 부족합니다';
  end if;

  update public.profiles set nickname = '지우', avatar_emoji = '🐰' where id = f1;
  update public.profiles set nickname = '민준', avatar_emoji = '🔥' where id = f2;
  update public.profiles set nickname = '서연', avatar_emoji = '🌙' where id = f3;

  -- 친구 관계 (양방향, 수락됨)
  insert into public.friendships (user_id, friend_id, status) values
    (reviewer, f1, 'accepted'), (f1, reviewer, 'accepted'),
    (reviewer, f2, 'accepted'), (f2, reviewer, 'accepted'),
    (reviewer, f3, 'accepted'), (f3, reviewer, 'accepted')
  on conflict do nothing;

  -- 친구들이 지금 듣는 곡.
  -- 지우는 리뷰어와 같은 곡을 듣게 해서 "같은 곡 하이라이트" 배너가 보이도록 한다.
  insert into public.now_playing (user_id, title, artist, source, is_playing, updated_at) values
    (reviewer, 'Supernova', 'aespa', 'appleMusic', true, now()),
    (f1, 'Supernova', 'aespa', 'melon', true, now()),
    (f2, 'Die With A Smile', 'Lady Gaga, Bruno Mars', 'spotify', true, now() - interval '3 min'),
    (f3, '한 페이지가 될 수 있게', 'DAY6', 'youtubeMusic', false, now() - interval '2 hour')
  on conflict (user_id) do update
    set title = excluded.title, artist = excluded.artist, source = excluded.source,
        is_playing = excluded.is_playing, updated_at = excluded.updated_at;

  -- 리뷰어의 플레이리스트 2개 (공개 범위가 서로 다르게)
  insert into public.playlists (owner_id, title, emoji, visibility, sort_order)
  values (reviewer, '출근길 텐션업', '🔥', 'public', 0)
  returning id into p1;

  insert into public.playlists (owner_id, title, emoji, visibility, sort_order)
  values (reviewer, '새벽 감성', '🌙', 'friends', 1)
  returning id into p2;

  -- 둘러보기 > 친구 탭이 비지 않도록 친구 플레이리스트도 하나
  insert into public.playlists (owner_id, title, emoji, visibility, sort_order)
  values (f1, '우리끼리 노래방', '🎤', 'friends', 0)
  returning id into p3;

  insert into public.playlist_songs (playlist_id, track_id, title, artist, position) values
    (p1, 1745281749, 'Supernova', 'aespa', 0),
    (p1, 1772644601, 'Whiplash', 'aespa', 1),
    (p1, 1773917064, 'APT.', '로제 & Bruno Mars', 2),
    (p1, 1744448416, 'How Sweet', 'NewJeans', 3),
    (p2, 1471938396, '한 페이지가 될 수 있게', 'DAY6', 0),
    (p2, 1726888402, 'Love wins all', '아이유', 1),
    (p2, 1657231962, 'Ditto', 'NewJeans', 2),
    (p3, 1440818346, '밤편지', '아이유', 0),
    (p3, 1570577415, '사건의 지평선', '윤하', 1);

  -- 친구가 리뷰어 플레이리스트에 누른 좋아요
  insert into public.playlist_likes (playlist_id, user_id) values
    (p1, f1), (p1, f2), (p2, f3)
  on conflict do nothing;

  -- 받은 반응
  insert into public.reactions (from_user, to_user, emoji, track_title) values
    (f1, reviewer, '❤️', 'Supernova'),
    (f2, reviewer, '🔥', 'Supernova')
  on conflict do nothing;

  raise notice '시드 완료 — reviewer=% friends=%,%,%', reviewer, f1, f2, f3;
end $$;
