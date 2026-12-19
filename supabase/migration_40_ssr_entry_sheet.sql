-- Migration 40: fondasi data SSR Entry Sheet bersatu (19 Des 2026).
-- Idempoten: aman dijalankan ulang. App versi baru toleran kolom
-- belum ada (retry tanpa kolom baru + titip lokal), app lama tetap
-- jalan (semua kolom nullable/default).
--
-- Semantik kolom baru di transactions:
--   title           judul terpisah dari note
--   tags            tag terpisah (dulu dibakar [Tag] ke note)
--   currency        mata uang asal yang diketik user (sisi asal)
--   amount_original nominal dalam currency
--   amount_to       nominal DITERIMA dompet tujuan transfer, dalam
--                   mata uang dompet tujuan (beda mata uang eksplisit);
--                   null = tujuan menerima amount (perilaku lama)
--   fx_rate         IDR per 1 unit currency saat simpan
--   fee_amount      biaya admin dalam mata uang dompet ASAL;
--                   asal keluar nominal + fee, tujuan terima utuh
--   updated_at      cap ubah terakhir (trigger)
-- amount tetap nominal utama IDR kanonis (laporan/budget tak berubah).

-- Mata uang dompet (migration_23) dipastikan ada untuk view saldo.
alter table public.wallets
  add column if not exists currency text not null default 'IDR';

alter table public.transactions
  add column if not exists title text,
  add column if not exists tags text[],
  add column if not exists currency text,
  add column if not exists amount_original numeric,
  add column if not exists amount_to numeric,
  add column if not exists fx_rate numeric,
  add column if not exists fee_amount numeric,
  add column if not exists updated_at timestamptz;

comment on column public.transactions.title is
  'Judul transaksi, terpisah dari note (migration_40)';
comment on column public.transactions.tags is
  'Tag transaksi, terpisah dari note (migration_40)';
comment on column public.transactions.currency is
  'Mata uang asal yang diketik user, sisi asal transfer (migration_40)';
comment on column public.transactions.amount_original is
  'Nominal dalam currency (migration_40)';
comment on column public.transactions.amount_to is
  'Nominal diterima dompet tujuan transfer dalam mata uang tujuan; null = amount (migration_40)';
comment on column public.transactions.fx_rate is
  'IDR per 1 unit currency saat simpan (migration_40)';
comment on column public.transactions.fee_amount is
  'Biaya admin dalam mata uang dompet asal; asal keluar nominal+fee (migration_40)';

-- Batasan nilai (idempoten lewat cek katalog).
do $$
begin
  if not exists (select 1 from pg_constraint
                 where conname = 'transactions_amount_original_pos') then
    alter table public.transactions
      add constraint transactions_amount_original_pos
      check (amount_original is null or amount_original > 0);
  end if;
  if not exists (select 1 from pg_constraint
                 where conname = 'transactions_amount_to_pos') then
    alter table public.transactions
      add constraint transactions_amount_to_pos
      check (amount_to is null or amount_to > 0);
  end if;
  if not exists (select 1 from pg_constraint
                 where conname = 'transactions_fx_rate_pos') then
    alter table public.transactions
      add constraint transactions_fx_rate_pos
      check (fx_rate is null or fx_rate > 0);
  end if;
  if not exists (select 1 from pg_constraint
                 where conname = 'transactions_fee_amount_nonneg') then
    alter table public.transactions
      add constraint transactions_fee_amount_nonneg
      check (fee_amount is null or fee_amount >= 0);
  end if;
  if not exists (select 1 from pg_constraint
                 where conname = 'transactions_currency_code') then
    alter table public.transactions
      add constraint transactions_currency_code
      check (currency is null or currency ~ '^[A-Z]{3}$');
  end if;
end $$;

-- updated_at: backfill dari created_at, default now(), trigger ubah.
update public.transactions
set updated_at = coalesce(created_at, now())
where updated_at is null;

alter table public.transactions
  alter column updated_at set default now(),
  alter column updated_at set not null;

create or replace function public.set_tx_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end $$;

drop trigger if exists trg_transactions_updated_at on public.transactions;
create trigger trg_transactions_updated_at
  before update on public.transactions
  for each row execute function public.set_tx_updated_at();

-- Backfill judul/tag dari format bakar lama
-- "{judul} · [{tag}] · {catatan}" HANYA pola yang yakin: segmen tag
-- murni berisi label chip dikenal (dua bahasa), judul satu segmen
-- tanpa '·'. Catatan biasa ber-'·' atau ber-[..] tidak disentuh.
-- Sesudah backfill note tinggal catatan aslinya (null bila kosong).

-- Pola A: judul · [tag] · catatan
update public.transactions t
set title = trim(s.m[1]),
    tags = array(select x[1] from regexp_matches(s.m[2], '\[([^\]]+)\]', 'g') x),
    note = nullif(trim(s.m[3]), '')
from (
  select id,
         regexp_match(note,
           '^([^·]+) · (\[(?:Reimburse|Bagi tagihan|Split Bill|CC/Paylater)\](?:\[(?:Reimburse|Bagi tagihan|Split Bill|CC/Paylater)\])*) · (.+)$') as m
  from public.transactions
  where title is null and tags is null and note is not null
) s
where t.id = s.id and s.m is not null;

-- Pola B: judul · [tag]  (tanpa catatan)
update public.transactions t
set title = trim(s.m[1]),
    tags = array(select x[1] from regexp_matches(s.m[2], '\[([^\]]+)\]', 'g') x),
    note = null
from (
  select id,
         regexp_match(note,
           '^([^·]+) · (\[(?:Reimburse|Bagi tagihan|Split Bill|CC/Paylater)\](?:\[(?:Reimburse|Bagi tagihan|Split Bill|CC/Paylater)\])*)$') as m
  from public.transactions
  where title is null and tags is null and note is not null
) s
where t.id = s.id and s.m is not null;

-- Pola C: [tag] · catatan  (tanpa judul)
update public.transactions t
set tags = array(select x[1] from regexp_matches(s.m[1], '\[([^\]]+)\]', 'g') x),
    note = nullif(trim(s.m[2]), '')
from (
  select id,
         regexp_match(note,
           '^(\[(?:Reimburse|Bagi tagihan|Split Bill|CC/Paylater)\](?:\[(?:Reimburse|Bagi tagihan|Split Bill|CC/Paylater)\])*) · (.+)$') as m
  from public.transactions
  where title is null and tags is null and note is not null
) s
where t.id = s.id and s.m is not null;

-- Pola D: [tag] saja
update public.transactions t
set tags = array(select x[1] from regexp_matches(s.m[1], '\[([^\]]+)\]', 'g') x),
    note = null
from (
  select id,
         regexp_match(note,
           '^(\[(?:Reimburse|Bagi tagihan|Split Bill|CC/Paylater)\](?:\[(?:Reimburse|Bagi tagihan|Split Bill|CC/Paylater)\])*)$') as m
  from public.transactions
  where title is null and tags is null and note is not null
) s
where t.id = s.id and s.m is not null;

-- View saldo: kenal fee + nominal terima + nominal asal semata uang
-- dompet. Cermin txWalletLegs di client (guest + delta outbox).
-- Kaki asal dan kaki tujuan dijumlah terpisah supaya transfer ke
-- dompet sendiri net-nya hanya -fee.
create or replace view public.wallet_balance
with (security_invoker = true) as
select
  w.org_id,
  w.id as wallet_id,
  coalesce(sum(
    (case
       when t.wallet_id = w.id and t.type = 'in' then
         case when t.currency = w.currency
                   and t.amount_original is not null
              then t.amount_original else t.amount end
       when t.wallet_id = w.id and t.type in ('out', 'transfer') then
         -(case when t.currency = w.currency
                     and t.amount_original is not null
                then t.amount_original else t.amount end)
         - coalesce(t.fee_amount, 0)
       else 0 end)
    +
    (case
       when t.type = 'transfer' and t.to_wallet_id = w.id
         then coalesce(t.amount_to, t.amount)
       else 0 end)
  ), 0)::numeric as balance
from public.wallets w
left join public.transactions t
  on t.org_id = w.org_id
 and (t.wallet_id = w.id or t.to_wallet_id = w.id)
group by w.org_id, w.id;

grant select on public.wallet_balance to authenticated;
