-- ObjectifPrix: cloud storage shared by iPhone and Linux.
-- Run this script once in Supabase SQL Editor.
--
-- Each goal is stored as one row so edits on different devices can be merged
-- independently. The client must use the publishable key, never service_role.

create table if not exists public.goal_records (
    user_id uuid not null references auth.users(id) on delete cascade,
    goal_id uuid not null,
    payload jsonb not null,
    updated_at timestamptz not null default now(),
    deleted boolean not null default false,
    primary key (user_id, goal_id)
);

create index if not exists goal_records_user_updated_idx
    on public.goal_records (user_id, updated_at desc);

alter table public.goal_records enable row level security;

drop policy if exists "Users can read their own goals" on public.goal_records;
create policy "Users can read their own goals"
    on public.goal_records for select
    to authenticated
    using (auth.uid() = user_id);

drop policy if exists "Users can insert their own goals" on public.goal_records;
create policy "Users can insert their own goals"
    on public.goal_records for insert
    to authenticated
    with check (auth.uid() = user_id);

drop policy if exists "Users can update their own goals" on public.goal_records;
create policy "Users can update their own goals"
    on public.goal_records for update
    to authenticated
    using (auth.uid() = user_id)
    with check (auth.uid() = user_id);

drop policy if exists "Users can delete their own goals" on public.goal_records;
create policy "Users can delete their own goals"
    on public.goal_records for delete
    to authenticated
    using (auth.uid() = user_id);

grant select, insert, update, delete on public.goal_records to authenticated;
