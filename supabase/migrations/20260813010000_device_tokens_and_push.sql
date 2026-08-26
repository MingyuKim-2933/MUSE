-- FCM 푸시 토큰 저장 + 푸시 트리거용 웹훅
-- Supabase 대시보드 > SQL Editor 또는 Management API로 실행.

create table public.device_tokens (
  user_id uuid not null references public.profiles(id) on delete cascade,
  token text not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, token)
);

alter table public.device_tokens enable row level security;

create policy "tokens_select" on public.device_tokens
  for select to authenticated using (user_id = auth.uid());
create policy "tokens_insert" on public.device_tokens
  for insert to authenticated with check (user_id = auth.uid());
create policy "tokens_update" on public.device_tokens
  for update to authenticated using (user_id = auth.uid());
create policy "tokens_delete" on public.device_tokens
  for delete to authenticated using (user_id = auth.uid());

-- 웹훅(트리거 → Edge Function 호출)은 pg_net 확장으로 http POST를 보낸다
create extension if not exists pg_net;
