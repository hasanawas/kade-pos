-- Grocery POS: initial schema.
-- Every shop's rows live in the same tables and are kept apart by tenant_id and Row Level Security.
-- Version 1 runs one shop with one branch, but tenant_id and store_id are on every row from day one.

create extension if not exists pgcrypto;

-- ---------- Shops (tenants) and who may log in to them ----------

create table public.tenants (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  plan text not null default 'trial',          -- trial, basic, multi_branch
  status text not null default 'trial',        -- trial, active, suspended
  currency text not null default 'LKR',
  created_at timestamptz not null default now()
);

create table public.members (
  auth_user_id uuid primary key references auth.users (id) on delete cascade,
  tenant_id uuid not null references public.tenants (id) on delete cascade,
  role text not null default 'owner',
  created_at timestamptz not null default now()
);

create or replace function public.current_tenant_id() returns uuid
language sql stable security definer set search_path = public as $$
  select tenant_id from public.members where auth_user_id = auth.uid()
$$;

-- ---------- Common columns ----------
-- id is a UUID made on the device, so tills can create rows offline.
-- updated_at is always set by the server (clock_timestamp gives each row a distinct time),
-- which is what devices use as their "changed since" cursor when pulling.

create or replace function public.touch_row() returns trigger
language plpgsql as $$
begin
  new.updated_at := clock_timestamp();
  return new;
end $$;

-- ---------- Shop data tables ----------

create table public.stores (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  name text not null default '',
  address text not null default '',
  phone text not null default '',
  receipt_header text not null default '',
  receipt_footer text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1
);

create table public.devices (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  name text not null default '',
  bill_prefix text not null default 'A',
  last_synced_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.staff (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  name text not null,
  role text not null check (role in ('owner', 'manager', 'cashier')),
  pin_hash text not null,
  active boolean not null default true,
  max_discount_pct numeric(5,2) not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1
);

create table public.categories (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  name text not null,
  parent_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1
);

create table public.products (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  name text not null,
  name_si text not null default '',
  name_ta text not null default '',
  barcode text not null default '',
  extra_barcodes text[] not null default '{}',
  category_id uuid,
  unit text not null default 'each',
  sold_by_weight boolean not null default false,
  cost_cents bigint not null default 0,
  price_cents bigint not null default 0,
  mrp_cents bigint not null default 0,
  tax_rate numeric(5,2) not null default 0,
  reorder_level numeric(12,3) not null default 0,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1
);
create index on public.products (tenant_id, barcode);

create table public.customers (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  name text not null,
  phone text not null default '',
  credit_limit_cents bigint not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1
);

create table public.suppliers (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  name text not null,
  phone text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1
);

create table public.shifts (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  device_id uuid not null,
  staff_id uuid not null,
  opened_at timestamptz not null,
  closed_at timestamptz,
  opening_float_cents bigint not null default 0,
  expected_cash_cents bigint,
  counted_cash_cents bigint,
  difference_cents bigint,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1
);

create table public.sales (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  device_id uuid not null,
  staff_id uuid not null,
  shift_id uuid,
  bill_no text not null,
  customer_id uuid,
  subtotal_cents bigint not null,
  discount_cents bigint not null default 0,
  tax_cents bigint not null default 0,
  total_cents bigint not null,
  status text not null check (status in ('completed', 'voided', 'return')),
  original_sale_id uuid,
  voided_by uuid,
  void_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1,
  unique (tenant_id, bill_no)
);
create index on public.sales (tenant_id, created_at);

create table public.sale_items (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  sale_id uuid not null references public.sales (id),
  line_no int not null default 0,
  product_id uuid not null,
  name text not null,
  name_local text not null default '',
  qty numeric(12,3) not null,
  unit text not null default 'each',
  unit_price_cents bigint not null,
  cost_cents bigint not null default 0,
  discount_cents bigint not null default 0,
  tax_rate numeric(5,2) not null default 0,
  line_total_cents bigint not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1
);
create index on public.sale_items (sale_id);

create table public.payments (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  sale_id uuid not null references public.sales (id),
  method text not null check (method in ('cash', 'card', 'credit', 'bank', 'qr')),
  amount_cents bigint not null,
  tendered_cents bigint not null default 0,
  change_cents bigint not null default 0,
  reference text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1
);

create table public.stock_movements (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  product_id uuid not null,
  qty numeric(12,3) not null,
  reason text not null,
  source_id uuid,
  note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1
);
create index on public.stock_movements (tenant_id, product_id);

create table public.purchases (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  supplier_id uuid,
  invoice_no text not null default '',
  total_cents bigint not null default 0,
  staff_id uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1
);

create table public.purchase_items (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  purchase_id uuid not null references public.purchases (id),
  product_id uuid not null,
  qty numeric(12,3) not null,
  cost_cents bigint not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1
);

create table public.customer_ledger (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  customer_id uuid not null,
  amount_cents bigint not null,
  sale_id uuid,
  note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1
);

create table public.audit_log (
  id uuid primary key,
  tenant_id uuid not null references public.tenants (id),
  store_id uuid not null,
  staff_id uuid not null,
  approved_by uuid,
  action text not null,
  detail text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  version int not null default 1
);

-- ---------- Triggers, Row Level Security ----------

do $$
declare t text;
begin
  foreach t in array array['stores','staff','categories','products','customers','suppliers','shifts','sales',
                           'sale_items','payments','stock_movements','purchases','purchase_items','customer_ledger','audit_log']
  loop
    execute format('create trigger touch before insert or update on public.%I for each row execute function public.touch_row()', t);
    execute format('create index on public.%I (tenant_id, updated_at)', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy shop_rows on public.%I for all to authenticated
                      using (tenant_id = public.current_tenant_id())
                      with check (tenant_id = public.current_tenant_id())', t);
  end loop;
end $$;

alter table public.tenants enable row level security;
create policy own_shop on public.tenants for select to authenticated using (id = public.current_tenant_id());
alter table public.members enable row level security;
create policy own_membership on public.members for select to authenticated using (auth_user_id = auth.uid());
alter table public.devices enable row level security;
create policy shop_devices on public.devices for select to authenticated using (tenant_id = public.current_tenant_id());

-- ---------- Functions the app calls ----------

-- Which shop is the signed-in user part of?
create or replace function public.my_shop()
returns table (tenant_id uuid, store_id uuid, shop_name text, status text, has_data boolean)
language sql stable security definer set search_path = public as $$
  select t.id,
         (select s.id from public.stores s where s.tenant_id = t.id order by s.created_at limit 1),
         t.name, t.status,
         exists (select 1 from public.products p where p.tenant_id = t.id)
  from public.tenants t
  where t.id = public.current_tenant_id()
$$;

-- Receive a batch of changes from a till.
-- Sending the same batch twice is harmless: rows that never change after creation are
-- "insert if new", and editable rows are "last write wins" by server time.
create or replace function public.sync_push(changes jsonb, device jsonb)
returns int
language plpgsql security invoker set search_path = public as $$
declare
  tid uuid := public.current_tenant_id();
  c jsonb;
  t text;
  r jsonb;
  cols text;
  defaults jsonb;
  n int := 0;
  append_only text[] := array['sale_items','payments','stock_movements','customer_ledger','audit_log','purchase_items'];
  editable text[] := array['stores','staff','categories','products','customers','suppliers','shifts','sales','purchases'];
begin
  if tid is null then raise exception 'This login is not linked to a shop'; end if;
  if (select status from public.tenants where id = tid) = 'suspended' then
    raise exception 'This shop is suspended. Please contact your POS provider.';
  end if;

  for c in select value from jsonb_array_elements(changes) loop
    t := c->>'table';
    if not (t = any(append_only) or t = any(editable)) then
      raise exception 'Table % cannot be synced', t;
    end if;
    -- Columns an older app version does not send take their normal default.
    execute (
      select 'select jsonb_build_object(' || string_agg(format('%L, %s', column_name, column_default), ', ') || ')'
        from information_schema.columns
       where table_schema = 'public' and table_name = t and column_default is not null
    ) into defaults;
    -- The shop ID always comes from the login, never from the device.
    r := coalesce(defaults, '{}'::jsonb) || jsonb_strip_nulls(c->'row') || jsonb_build_object('tenant_id', tid);
    if t = any(append_only) then
      execute format(
        'insert into public.%I select * from jsonb_populate_record(null::public.%I, $1) on conflict (id) do nothing', t, t)
      using r;
    elsif t = any(editable) then
      select string_agg(format('%I = excluded.%I', column_name, column_name), ', ')
        into cols
        from information_schema.columns
       where table_schema = 'public' and table_name = t
         and column_name not in ('id', 'tenant_id', 'created_at');
      execute format(
        'insert into public.%I select * from jsonb_populate_record(null::public.%I, $1) on conflict (id) do update set %s',
        t, t, cols)
      using r;
    end if;
    n := n + 1;
  end loop;

  insert into public.devices (id, tenant_id, store_id, name, bill_prefix, last_synced_at)
  values ((device->>'id')::uuid, tid, (device->>'store_id')::uuid, coalesce(device->>'name', ''),
          coalesce(device->>'bill_prefix', 'A'), now())
  on conflict (id) do update set last_synced_at = now(), bill_prefix = excluded.bill_prefix
  where public.devices.tenant_id = tid;

  return n;
end $$;

-- Devices may only touch the devices table through sync_push.
create policy shop_devices_write on public.devices for insert to authenticated with check (tenant_id = public.current_tenant_id());
create policy shop_devices_update on public.devices for update to authenticated using (tenant_id = public.current_tenant_id());

-- ---------- Admin functions (run from the Supabase SQL editor, not from the app) ----------

-- Create a shop for a user who has already signed up (Authentication > Users > Add user).
create or replace function public.create_shop(shop_name text, owner_email text)
returns uuid
language plpgsql security definer set search_path = public as $$
declare tid uuid; uid uuid;
begin
  select id into uid from auth.users where email = owner_email;
  if uid is null then raise exception 'No user with email %', owner_email; end if;
  insert into public.tenants (name) values (shop_name) returning id into tid;
  insert into public.members (auth_user_id, tenant_id, role) values (uid, tid, 'owner');
  insert into public.stores (id, tenant_id, store_id, name)
    select sid, tid, sid, shop_name from (select gen_random_uuid() as sid) x;
  return tid;
end $$;

create or replace function public.set_shop_status(shop uuid, new_status text)
returns void
language sql security definer set search_path = public as $$
  update public.tenants set status = new_status where id = shop
$$;

revoke execute on function public.create_shop(text, text) from public, anon, authenticated;
revoke execute on function public.set_shop_status(uuid, text) from public, anon, authenticated;

-- Admin view: every shop and when its tills last synced.
create or replace view public.admin_shops with (security_invoker = true) as
  select t.id, t.name, t.plan, t.status, t.created_at,
         (select max(d.last_synced_at) from public.devices d where d.tenant_id = t.id) as last_synced_at,
         (select count(*) from public.sales s where s.tenant_id = t.id) as bills
  from public.tenants t;
revoke all on public.admin_shops from anon, authenticated;
