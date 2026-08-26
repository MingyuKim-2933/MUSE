-- 감상 히스토리: 곡이 바뀔 때마다 한 줄씩 기록
-- Supabase 대시보드 > SQL Editor 또는 Management API로 실행.

create table public.listening_history (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  artist text not null,
  source text not null,
  played_at timestamptz not null default now()
);

create index idx_history_user_time
  on public.listening_history(user_id, played_at desc);

alter table public.listening_history enable row level security;

-- 본인 기록만 읽고 쓸 수 있다 (통계는 본인용)
create policy "history_select" on public.listening_history
  for select to authenticated using (user_id = auth.uid());
create policy "history_insert" on public.listening_history
  for insert to authenticated with check (user_id = auth.uid());
create policy "history_delete" on public.listening_history
  for delete to authenticated using (user_id = auth.uid());

-- 오래된 기록 정리(90일)는 추후 pg_cron 도입 시 추가
