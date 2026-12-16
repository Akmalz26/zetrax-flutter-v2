-- Fase 4 Sosial (Chat Realtime Antar Pengguna, Blokir/Laporan) & Profil Full Customize (PRD §6.12 & §6.14)

-- 1. EXTEND PROFILES FOR CUSTOMIZATION & PRIVACY
alter table public.profiles
  add column if not exists status_text text not null default 'Siap mengatur keuangan',
  add column if not exists accent_color bigint not null default 4279463750,
  add column if not exists avatar_preset text not null default 'emerald',
  add column if not exists privacy_allow_messages text not null default 'everyone'
    check (privacy_allow_messages in ('everyone', 'contacts', 'none')),
  add column if not exists show_online_status boolean not null default true,
  add column if not exists show_read_receipts boolean not null default true,
  add column if not exists last_seen_at timestamptz default now();

-- Allow authenticated users to search public profile directory by username (contains zero PII/financial amounts)
alter policy "profiles_select_own" on public.profiles
  using ((select auth.uid()) is not null);

-- 2. PRIVATE SCHEMA HELPER FOR RECURSION-FREE MEMBERSHIP CHECK
create schema if not exists private;
grant usage on schema private to authenticated;

-- 3. BLOCKS & REPORTS (UGC Moderation - PRD §6.14 & App Store Policy)
create table if not exists public.blocks (
  blocker_id uuid not null references auth.users(id) on delete cascade,
  blocked_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

create index if not exists idx_blocks_blocked_id on public.blocks(blocked_id);

alter table public.blocks enable row level security;
grant select, insert, delete on public.blocks to authenticated;

create policy "blocks_select_involved" on public.blocks
  for select to authenticated
  using ((select auth.uid()) = blocker_id or (select auth.uid()) = blocked_id);

create policy "blocks_insert_own" on public.blocks
  for insert to authenticated
  with check ((select auth.uid()) = blocker_id);

create policy "blocks_delete_own" on public.blocks
  for delete to authenticated
  using ((select auth.uid()) = blocker_id);

create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references auth.users(id) on delete cascade,
  reported_user_id uuid not null references auth.users(id) on delete cascade,
  conversation_id uuid,
  reason text not null,
  created_at timestamptz not null default now()
);

create index if not exists idx_reports_reporter_id on public.reports(reporter_id);
create index if not exists idx_reports_reported_user_id on public.reports(reported_user_id);

alter table public.reports enable row level security;
grant select, insert on public.reports to authenticated;

create policy "reports_select_own" on public.reports
  for select to authenticated
  using ((select auth.uid()) = reporter_id);

create policy "reports_insert_own" on public.reports
  for insert to authenticated
  with check ((select auth.uid()) = reporter_id);

-- 4. CONVERSATIONS & MEMBERS
create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  type text not null default 'direct' check (type in ('direct', 'group')),
  created_by uuid references auth.users(id) on delete set null,
  last_message_text text not null default '',
  last_message_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create index if not exists idx_conversations_created_by on public.conversations(created_by);
create index if not exists idx_conversations_last_msg_at on public.conversations(last_message_at desc);

create table if not exists public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  is_muted boolean not null default false,
  last_read_at timestamptz,
  joined_at timestamptz not null default now(),
  primary key (conversation_id, user_id)
);

create index if not exists idx_conversation_members_user_id on public.conversation_members(user_id);

create or replace function private.is_conversation_member(p_conv_id uuid, p_uid uuid)
returns boolean
language sql
security definer
stable
set search_path = ''
as $$
  select exists (
    select 1
    from public.conversation_members cm
    where cm.conversation_id = p_conv_id
      and cm.user_id = p_uid
  );
$$;

revoke all on function private.is_conversation_member(uuid, uuid) from public, anon;
grant execute on function private.is_conversation_member(uuid, uuid) to authenticated;

alter table public.conversations enable row level security;
grant select, insert, update on public.conversations to authenticated;

create policy "conversations_select_member_or_creator" on public.conversations
  for select to authenticated
  using (
    created_by = (select auth.uid())
    or private.is_conversation_member(id, (select auth.uid()))
  );

create policy "conversations_insert_creator" on public.conversations
  for insert to authenticated
  with check (created_by = (select auth.uid()));

create policy "conversations_update_member" on public.conversations
  for update to authenticated
  using (private.is_conversation_member(id, (select auth.uid())))
  with check (private.is_conversation_member(id, (select auth.uid())));

alter table public.conversation_members enable row level security;
grant select, insert, update on public.conversation_members to authenticated;

create policy "conversation_members_select_member" on public.conversation_members
  for select to authenticated
  using (
    user_id = (select auth.uid())
    or private.is_conversation_member(conversation_id, (select auth.uid()))
  );

create policy "conversation_members_insert_creator_unblocked" on public.conversation_members
  for insert to authenticated
  with check (
    (
      user_id = (select auth.uid())
      or exists (
        select 1 from public.conversations c
        where c.id = conversation_id and c.created_by = (select auth.uid())
      )
    )
    and not exists (
      select 1 from public.blocks b
      where (b.blocker_id = user_id and b.blocked_id = (select auth.uid()))
         or (b.blocker_id = (select auth.uid()) and b.blocked_id = user_id)
    )
  );

create policy "conversation_members_update_own" on public.conversation_members
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- 5. MESSAGES
create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  content text not null,
  message_type text not null default 'text' check (message_type in ('text', 'summary_card')),
  shared_payload jsonb,
  reply_to_id uuid references public.messages(id) on delete set null,
  status text not null default 'sent' check (status in ('sent', 'delivered', 'read')),
  delivered_at timestamptz,
  read_at timestamptz,
  deleted_for_everyone boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists idx_messages_conv_created on public.messages(conversation_id, created_at asc);
create index if not exists idx_messages_sender_id on public.messages(sender_id);
create index if not exists idx_messages_reply_to_id on public.messages(reply_to_id);

alter table public.messages enable row level security;
grant select, insert, update on public.messages to authenticated;

create policy "messages_select_member" on public.messages
  for select to authenticated
  using (private.is_conversation_member(conversation_id, (select auth.uid())));

create policy "messages_insert_sender_member" on public.messages
  for insert to authenticated
  with check (
    sender_id = (select auth.uid())
    and private.is_conversation_member(conversation_id, (select auth.uid()))
  );

create policy "messages_update_member_receipt_or_sender" on public.messages
  for update to authenticated
  using (private.is_conversation_member(conversation_id, (select auth.uid())))
  with check (private.is_conversation_member(conversation_id, (select auth.uid())));

-- 6. ENABLE SUPABASE REALTIME FOR CHAT TABLES
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'messages'
  ) then
    alter publication supabase_realtime add table public.messages;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'conversations'
  ) then
    alter publication supabase_realtime add table public.conversations;
  end if;
end;
$$;
