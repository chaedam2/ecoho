-- 에코호 크리스마스 항해 · Supabase 설정
-- Supabase 왼쪽 메뉴 SQL Editor > New query 에 이 파일 내용을 모두 붙여 넣고 Run 을 누르세요.

-- 1) 모든 기록을 담는 표
create table if not exists public.docs (
  col text not null,                 -- 기록 종류 (crew, subs, ledger, items ...)
  id text not null,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (col, id)
);
alter table public.docs replica identity full;
alter table public.docs enable row level security;

-- 2) 보안 규칙
--    누구나 읽기 가능 (마을 화면에 필요)
drop policy if exists "read all" on public.docs;
create policy "read all" on public.docs for select using (true);
--    학생 활동(등록, 인증, 쪽지, 구매 등)은 링크가 있는 사람 누구나 쓰기 가능
--    단, 설정(config)은 로그인한 선생님만 바꿀 수 있음
drop policy if exists "game insert" on public.docs;
create policy "game insert" on public.docs for insert
  with check (col <> 'config' or auth.role() = 'authenticated');
drop policy if exists "game update" on public.docs;
create policy "game update" on public.docs for update
  using (col <> 'config' or auth.role() = 'authenticated')
  with check (col <> 'config' or auth.role() = 'authenticated');
--    삭제는 로그인한 선생님만
drop policy if exists "teacher delete" on public.docs;
create policy "teacher delete" on public.docs for delete
  using (auth.role() = 'authenticated');

-- 3) 실시간 공유 켜기 (쪽지, 승인, 베리가 모든 기기에 바로 반영)
do $$ begin
  alter publication supabase_realtime add table public.docs;
exception when duplicate_object then null; end $$;

-- 4) 인증 사진 보관함 (사진 한 장 최대 2MB, JPEG만)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('photos', 'photos', true, 2097152, array['image/jpeg'])
on conflict (id) do nothing;

drop policy if exists "photo read" on storage.objects;
create policy "photo read" on storage.objects for select using (bucket_id = 'photos');
drop policy if exists "photo upload" on storage.objects;
create policy "photo upload" on storage.objects for insert with check (bucket_id = 'photos');
drop policy if exists "photo delete" on storage.objects;
create policy "photo delete" on storage.objects for delete
  using (bucket_id = 'photos' and auth.role() = 'authenticated');
