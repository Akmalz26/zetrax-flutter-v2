-- Login audit trail table recording devices that sign in to a user's Zetrax account.
create table if not exists public.login_audit_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  device_name text not null,
  platform text not null,
  os_version text not null default '',
  login_method text not null default 'password',
  app_version text not null default '1.0.0',
  logged_in_at timestamptz not null default now()
);

create index if not exists idx_login_audit_logs_user_logged_in
  on public.login_audit_logs(user_id, logged_in_at desc);

alter table public.login_audit_logs enable row level security;
grant select, insert, delete on public.login_audit_logs to authenticated;

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'login_audit_logs' and policyname = 'login_audit_logs_select_own'
  ) then
    create policy "login_audit_logs_select_own" on public.login_audit_logs
      for select to authenticated
      using ((select auth.uid()) = user_id);
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'login_audit_logs' and policyname = 'login_audit_logs_insert_own'
  ) then
    create policy "login_audit_logs_insert_own" on public.login_audit_logs
      for insert to authenticated
      with check ((select auth.uid()) = user_id);
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'login_audit_logs' and policyname = 'login_audit_logs_delete_own'
  ) then
    create policy "login_audit_logs_delete_own" on public.login_audit_logs
      for delete to authenticated
      using ((select auth.uid()) = user_id);
  end if;
end;
$$;
