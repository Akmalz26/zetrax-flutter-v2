-- Zetrax Initial Production Schema, RLS Policies, Indexes, and Helper Functions
-- Follows Supabase Postgres Best Practices (RLS with (select auth.uid()), FK indexes, strict search_path)

-- 1. PROFILES
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique,
  display_name text not null default 'Pengguna Zetrax',
  avatar_url text,
  banner_url text,
  bio text not null default 'Mengatur uang dengan tenang',
  locale text not null default 'id',
  theme_mode text not null default 'system' check (theme_mode in ('system', 'light', 'dark')),
  primary_currency text not null default 'IDR',
  hide_balance_by_default boolean not null default false,
  onboarding_completed boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
grant select, insert, update, delete on public.profiles to authenticated;

create policy "profiles_select_own" on public.profiles
  for select to authenticated
  using ((select auth.uid()) = id);

create policy "profiles_insert_own" on public.profiles
  for insert to authenticated
  with check ((select auth.uid()) = id);

create policy "profiles_update_own" on public.profiles
  for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

create policy "profiles_delete_own" on public.profiles
  for delete to authenticated
  using ((select auth.uid()) = id);

-- 2. CATEGORIES (user_id IS NULL = built-in system categories)
create table if not exists public.categories (
  id text primary key,
  user_id uuid references auth.users(id) on delete cascade,
  name text not null,
  type text not null check (type in ('income', 'expense')),
  icon_symbol text not null,
  color_value bigint not null,
  is_built_in boolean not null default false,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create index if not exists idx_categories_user_id on public.categories(user_id);

alter table public.categories enable row level security;
grant select on public.categories to anon, authenticated;
grant insert, update, delete on public.categories to authenticated;

create policy "categories_select_builtin_or_own" on public.categories
  for select to anon, authenticated
  using (user_id is null or user_id = (select auth.uid()));

create policy "categories_insert_own" on public.categories
  for insert to authenticated
  with check (user_id = (select auth.uid()) and is_built_in = false);

create policy "categories_update_own" on public.categories
  for update to authenticated
  using (user_id = (select auth.uid()) and is_built_in = false)
  with check (user_id = (select auth.uid()) and is_built_in = false);

create policy "categories_delete_own" on public.categories
  for delete to authenticated
  using (user_id = (select auth.uid()) and is_built_in = false);

insert into public.categories (id, user_id, name, type, icon_symbol, color_value, is_built_in, sort_order)
values
  ('cat_food', null, 'Makan & minum', 'expense', 'fork.knife', 4279463750, true, 1),
  ('cat_shopping', null, 'Belanja', 'expense', 'cart', 4286884156, true, 2),
  ('cat_transport', null, 'Transportasi', 'expense', 'car.fill', 4291262769, true, 3),
  ('cat_entertainment', null, 'Hiburan', 'expense', 'music.note', 4284704497, true, 4),
  ('cat_bills', null, 'Tagihan', 'expense', 'bolt.fill', 4293571336, true, 5),
  ('cat_health', null, 'Kesehatan', 'expense', 'heart.fill', 4293870660, true, 6),
  ('cat_education', null, 'Pendidikan', 'expense', 'book.fill', 4279145961, true, 7),
  ('cat_other_exp', null, 'Lainnya', 'expense', 'plus.circle.fill', 4284052071, true, 8),
  ('cat_salary', null, 'Gaji', 'income', 'banknote.fill', 4279463750, true, 1),
  ('cat_freelance', null, 'Freelance', 'income', 'folder', 4279079048, true, 2),
  ('cat_gift', null, 'Hadiah', 'income', 'gift.fill', 4292441862, true, 3),
  ('cat_other_inc', null, 'Lainnya', 'income', 'plus.circle.fill', 4284052071, true, 4)
on conflict (id) do update set
  name = excluded.name,
  type = excluded.type,
  icon_symbol = excluded.icon_symbol,
  color_value = excluded.color_value,
  is_built_in = excluded.is_built_in,
  sort_order = excluded.sort_order;

-- 3. WALLETS
create table if not exists public.wallets (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  type text not null check (type in ('cash', 'bank', 'ewallet', 'creditCard', 'other')),
  icon_symbol text not null default 'wallet.pass',
  color_value bigint not null default 4279463750,
  initial_balance bigint not null default 0,
  current_balance bigint not null default 0,
  currency text not null default 'IDR',
  is_default boolean not null default false,
  is_archived boolean not null default false,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_wallets_user_id on public.wallets(user_id);

alter table public.wallets enable row level security;
grant select, insert, update, delete on public.wallets to authenticated;

create policy "wallets_select_own" on public.wallets
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "wallets_insert_own" on public.wallets
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "wallets_update_own" on public.wallets
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "wallets_delete_own" on public.wallets
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- 4. TRANSACTIONS
create table if not exists public.transactions (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  type text not null check (type in ('income', 'expense', 'transfer')),
  amount bigint not null check (amount >= 0),
  wallet_id text not null references public.wallets(id) on delete cascade,
  destination_wallet_id text references public.wallets(id) on delete set null,
  admin_fee bigint not null default 0,
  category_id text references public.categories(id) on delete set null,
  title text not null,
  note text not null default '',
  occurred_at timestamptz not null,
  source text not null default 'manual' check (source in ('manual', 'voice', 'scan')),
  attachment_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_transactions_user_occurred on public.transactions(user_id, occurred_at desc);
create index if not exists idx_transactions_wallet_id on public.transactions(wallet_id);
create index if not exists idx_transactions_dest_wallet_id on public.transactions(destination_wallet_id);
create index if not exists idx_transactions_category_id on public.transactions(category_id);

alter table public.transactions enable row level security;
grant select, insert, update, delete on public.transactions to authenticated;

create policy "transactions_select_own" on public.transactions
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "transactions_insert_own" on public.transactions
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "transactions_update_own" on public.transactions
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "transactions_delete_own" on public.transactions
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- 5. BUDGETS
create table if not exists public.budgets (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  category_id text not null references public.categories(id) on delete cascade,
  limit_amount bigint not null check (limit_amount >= 0),
  period text not null default 'monthly',
  updated_at timestamptz not null default now(),
  unique (user_id, category_id, period)
);

create index if not exists idx_budgets_user_id on public.budgets(user_id);
create index if not exists idx_budgets_category_id on public.budgets(category_id);

alter table public.budgets enable row level security;
grant select, insert, update, delete on public.budgets to authenticated;

create policy "budgets_select_own" on public.budgets
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "budgets_insert_own" on public.budgets
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "budgets_update_own" on public.budgets
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "budgets_delete_own" on public.budgets
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- 6. SAVING GOALS & DEPOSITS
create table if not exists public.saving_goals (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  target_amount bigint not null check (target_amount >= 0),
  current_amount bigint not null default 0,
  deadline timestamptz,
  icon_symbol text not null default 'shield.fill',
  color_value bigint not null default 4279463750,
  source_wallet_id text references public.wallets(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_saving_goals_user_id on public.saving_goals(user_id);
create index if not exists idx_saving_goals_source_wallet_id on public.saving_goals(source_wallet_id);

alter table public.saving_goals enable row level security;
grant select, insert, update, delete on public.saving_goals to authenticated;

create policy "saving_goals_select_own" on public.saving_goals
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "saving_goals_insert_own" on public.saving_goals
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "saving_goals_update_own" on public.saving_goals
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "saving_goals_delete_own" on public.saving_goals
  for delete to authenticated
  using ((select auth.uid()) = user_id);

create table if not exists public.goal_deposits (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  goal_id text not null references public.saving_goals(id) on delete cascade,
  amount bigint not null,
  wallet_id text references public.wallets(id) on delete set null,
  occurred_at timestamptz not null default now()
);

create index if not exists idx_goal_deposits_user_id on public.goal_deposits(user_id);
create index if not exists idx_goal_deposits_goal_id on public.goal_deposits(goal_id);
create index if not exists idx_goal_deposits_wallet_id on public.goal_deposits(wallet_id);

alter table public.goal_deposits enable row level security;
grant select, insert, update, delete on public.goal_deposits to authenticated;

create policy "goal_deposits_select_own" on public.goal_deposits
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "goal_deposits_insert_own" on public.goal_deposits
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "goal_deposits_update_own" on public.goal_deposits
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "goal_deposits_delete_own" on public.goal_deposits
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- 7. INSTALLMENTS & PAYMENTS
create table if not exists public.installments (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  total_amount bigint not null,
  total_tenor integer not null,
  paid_tenor integer not null default 0,
  monthly_amount bigint not null,
  due_day integer not null default 5 check (due_day between 1 and 31),
  interest_rate double precision not null default 0,
  wallet_id text references public.wallets(id) on delete set null,
  status text not null default 'active' check (status in ('active', 'due', 'overdue', 'paidOff')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_installments_user_id on public.installments(user_id);
create index if not exists idx_installments_wallet_id on public.installments(wallet_id);

alter table public.installments enable row level security;
grant select, insert, update, delete on public.installments to authenticated;

create policy "installments_select_own" on public.installments
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "installments_insert_own" on public.installments
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "installments_update_own" on public.installments
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "installments_delete_own" on public.installments
  for delete to authenticated
  using ((select auth.uid()) = user_id);

create table if not exists public.installment_payments (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  installment_id text not null references public.installments(id) on delete cascade,
  transaction_id text references public.transactions(id) on delete set null,
  paid_at timestamptz not null default now()
);

create index if not exists idx_installment_payments_user_id on public.installment_payments(user_id);
create index if not exists idx_installment_payments_inst_id on public.installment_payments(installment_id);
create index if not exists idx_installment_payments_tx_id on public.installment_payments(transaction_id);

alter table public.installment_payments enable row level security;
grant select, insert, update, delete on public.installment_payments to authenticated;

create policy "installment_payments_select_own" on public.installment_payments
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "installment_payments_insert_own" on public.installment_payments
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "installment_payments_update_own" on public.installment_payments
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "installment_payments_delete_own" on public.installment_payments
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- 8. NOTIFICATIONS
create table if not exists public.notifications (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  body text not null,
  type text not null default 'system',
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists idx_notifications_user_created on public.notifications(user_id, created_at desc);

alter table public.notifications enable row level security;
grant select, insert, update, delete on public.notifications to authenticated;

create policy "notifications_select_own" on public.notifications
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "notifications_insert_own" on public.notifications
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "notifications_update_own" on public.notifications
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "notifications_delete_own" on public.notifications
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- 9. AI CONVERSATIONS & MESSAGES
create table if not exists public.ai_conversations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null default 'Percakapan Baru',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_ai_conversations_user_id on public.ai_conversations(user_id);

alter table public.ai_conversations enable row level security;
grant select, insert, update, delete on public.ai_conversations to authenticated;

create policy "ai_conversations_select_own" on public.ai_conversations
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "ai_conversations_insert_own" on public.ai_conversations
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "ai_conversations_update_own" on public.ai_conversations
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "ai_conversations_delete_own" on public.ai_conversations
  for delete to authenticated
  using ((select auth.uid()) = user_id);

create table if not exists public.ai_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.ai_conversations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('user', 'assistant')),
  content text not null,
  model_used text,
  feedback text check (feedback in ('helpful', 'inaccurate')),
  created_at timestamptz not null default now()
);

create index if not exists idx_ai_messages_conversation_id on public.ai_messages(conversation_id);
create index if not exists idx_ai_messages_user_id on public.ai_messages(user_id);

alter table public.ai_messages enable row level security;
grant select, insert, update, delete on public.ai_messages to authenticated;

create policy "ai_messages_select_own" on public.ai_messages
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "ai_messages_insert_own" on public.ai_messages
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "ai_messages_update_own" on public.ai_messages
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "ai_messages_delete_own" on public.ai_messages
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- 10. ROLLING GEMINI MODEL STATE (Strictly service_role only)
create table if not exists public.ai_model_states (
  model_id text primary key,
  display_name text not null,
  priority_order integer not null,
  is_next boolean not null default false,
  cooldown_until timestamptz,
  total_requests bigint not null default 0,
  total_failures bigint not null default 0,
  last_status_code integer,
  last_error text,
  last_used_at timestamptz,
  updated_at timestamptz not null default now()
);

alter table public.ai_model_states enable row level security;
revoke all on public.ai_model_states from public, anon, authenticated;
grant all on public.ai_model_states to service_role;

create policy "ai_model_states_service_role_only" on public.ai_model_states
  for all to service_role
  using (true)
  with check (true);

insert into public.ai_model_states (model_id, display_name, priority_order, is_next)
values
  ('gemini-2.5-flash-lite', 'Gemini 2.5 Flash Lite', 1, true),
  ('gemini-2.5-flash', 'Gemini 2.5 Flash', 2, false),
  ('gemini-3-flash-preview', 'Gemini 3 Flash', 3, false),
  ('gemini-3.5-flash', 'Gemini 3.5 Flash', 4, false),
  ('gemini-3.5-flash-lite', 'Gemini 3.5 Flash Lite', 5, false)
on conflict (model_id) do update set
  display_name = excluded.display_name,
  priority_order = excluded.priority_order;

-- 11. TRIGGERS & SECURE FUNCTIONS
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_display text;
  v_username text;
begin
  v_display := coalesce(
    nullif(trim(new.raw_user_meta_data->>'display_name'), ''),
    nullif(trim(new.raw_user_meta_data->>'full_name'), ''),
    split_part(coalesce(new.email, 'Pengguna'), '@', 1)
  );
  v_username := lower(regexp_replace(split_part(coalesce(new.email, 'user'), '@', 1), '[^a-zA-Z0-9_]', '', 'g'));
  if v_username = '' then
    v_username := 'user';
  end if;
  v_username := v_username || '_' || substr(new.id::text, 1, 6);

  insert into public.profiles (id, display_name, username)
  values (new.id, v_display, v_username)
  on conflict (id) do nothing;

  return new;
end;
$$;

revoke all on function public.handle_new_user() from public, anon, authenticated;

do $$
begin
  if not exists (
    select 1 from pg_trigger where tgname = 'on_auth_user_created'
  ) then
    create trigger on_auth_user_created
      after insert on auth.users
      for each row execute function public.handle_new_user();
  end if;
end;
$$;

create or replace function public.get_service_secret(p_name text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_secret text;
begin
  select decrypted_secret into v_secret
  from vault.decrypted_secrets
  where name = p_name
  order by created_at desc
  limit 1;
  return v_secret;
end;
$$;

revoke all on function public.get_service_secret(text) from public, anon, authenticated;
grant execute on function public.get_service_secret(text) to service_role;
