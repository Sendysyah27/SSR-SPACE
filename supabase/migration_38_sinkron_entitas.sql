-- ========== migration_38_sinkron_entitas.sql ==========
-- SSR SPACE migration 38: sinkron cloud target/utang/tagihan/patungan
-- (sisa P1-6, 2026-12-18). Empat entitas yang sebelumnya hanya prefs
-- satu HP kini punya tabel workspace: savings_goals (target nabung),
-- debt_records (utang-piutang), recurring_bills (tagihan rutin +
-- riwayat bayar di dalam payload), bill_splits (patungan).
--
-- Model: satu baris per entitas per workspace. id = uuid stabil dari
-- client (id lama non-uuid dinormalisasi client jadi uuid v5
-- deterministik, jadi migrasi ulang/restore tidak menggandakan).
-- payload jsonb = bentuk toJson model lokal persis (payload->>'id'
-- wajib sama dengan id). updated_at = cap waktu client untuk
-- last-write-wins; deleted_at = tombstone (hapus tidak bangkit lagi).
-- Trigger LWW menolak update yang lebih tua dari baris tersimpan,
-- jadi push basi dari perangkat lain tidak menimpa yang lebih baru.
--
-- RLS persis pola wallets/budgets: hanya member workspace (exists
-- org_members), anon dicabut grant-nya. Idempotent: if not exists +
-- drop policy if exists, aman dijalankan ulang.

-- Penjaga last-write-wins + identitas baris tidak bisa dipindah.
create or replace function public.entity_lww_guard()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.updated_at < old.updated_at then
    return old;
  end if;
  new.org_id := old.org_id;
  new.id := old.id;
  new.created_at := old.created_at;
  return new;
end $$;

-- 1. Target nabung.
create table if not exists savings_goals (
  org_id uuid not null references organizations(id) on delete cascade,
  id uuid not null,
  payload jsonb not null check (jsonb_typeof(payload) = 'object'),
  updated_at timestamptz not null,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  primary key (org_id, id),
  check (payload->>'id' = id::text)
);
create index if not exists savings_goals_org_updated_idx
  on savings_goals (org_id, updated_at);
alter table savings_goals enable row level security;
drop policy if exists "member savings_goals" on savings_goals;
create policy "member savings_goals" on savings_goals for all
  using (exists (select 1 from org_members m
                 where m.org_id = savings_goals.org_id
                   and m.user_id = auth.uid()))
  with check (exists (select 1 from org_members m
                      where m.org_id = savings_goals.org_id
                        and m.user_id = auth.uid()));
revoke all on savings_goals from anon;
grant select, insert, update, delete on savings_goals to authenticated;
drop trigger if exists savings_goals_lww on savings_goals;
create trigger savings_goals_lww
  before update on savings_goals
  for each row execute function public.entity_lww_guard();

-- 2. Utang-piutang.
create table if not exists debt_records (
  org_id uuid not null references organizations(id) on delete cascade,
  id uuid not null,
  payload jsonb not null check (jsonb_typeof(payload) = 'object'),
  updated_at timestamptz not null,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  primary key (org_id, id),
  check (payload->>'id' = id::text)
);
create index if not exists debt_records_org_updated_idx
  on debt_records (org_id, updated_at);
alter table debt_records enable row level security;
drop policy if exists "member debt_records" on debt_records;
create policy "member debt_records" on debt_records for all
  using (exists (select 1 from org_members m
                 where m.org_id = debt_records.org_id
                   and m.user_id = auth.uid()))
  with check (exists (select 1 from org_members m
                      where m.org_id = debt_records.org_id
                        and m.user_id = auth.uid()));
revoke all on debt_records from anon;
grant select, insert, update, delete on debt_records to authenticated;
drop trigger if exists debt_records_lww on debt_records;
create trigger debt_records_lww
  before update on debt_records
  for each row execute function public.entity_lww_guard();

-- 3. Tagihan rutin (riwayat bayar ikut di payload.payments).
create table if not exists recurring_bills (
  org_id uuid not null references organizations(id) on delete cascade,
  id uuid not null,
  payload jsonb not null check (jsonb_typeof(payload) = 'object'),
  updated_at timestamptz not null,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  primary key (org_id, id),
  check (payload->>'id' = id::text)
);
create index if not exists recurring_bills_org_updated_idx
  on recurring_bills (org_id, updated_at);
alter table recurring_bills enable row level security;
drop policy if exists "member recurring_bills" on recurring_bills;
create policy "member recurring_bills" on recurring_bills for all
  using (exists (select 1 from org_members m
                 where m.org_id = recurring_bills.org_id
                   and m.user_id = auth.uid()))
  with check (exists (select 1 from org_members m
                      where m.org_id = recurring_bills.org_id
                        and m.user_id = auth.uid()));
revoke all on recurring_bills from anon;
grant select, insert, update, delete on recurring_bills to authenticated;
drop trigger if exists recurring_bills_lww on recurring_bills;
create trigger recurring_bills_lww
  before update on recurring_bills
  for each row execute function public.entity_lww_guard();

-- 4. Patungan.
create table if not exists bill_splits (
  org_id uuid not null references organizations(id) on delete cascade,
  id uuid not null,
  payload jsonb not null check (jsonb_typeof(payload) = 'object'),
  updated_at timestamptz not null,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  primary key (org_id, id),
  check (payload->>'id' = id::text)
);
create index if not exists bill_splits_org_updated_idx
  on bill_splits (org_id, updated_at);
alter table bill_splits enable row level security;
drop policy if exists "member bill_splits" on bill_splits;
create policy "member bill_splits" on bill_splits for all
  using (exists (select 1 from org_members m
                 where m.org_id = bill_splits.org_id
                   and m.user_id = auth.uid()))
  with check (exists (select 1 from org_members m
                      where m.org_id = bill_splits.org_id
                        and m.user_id = auth.uid()));
revoke all on bill_splits from anon;
grant select, insert, update, delete on bill_splits to authenticated;
drop trigger if exists bill_splits_lww on bill_splits;
create trigger bill_splits_lww
  before update on bill_splits
  for each row execute function public.entity_lww_guard();
