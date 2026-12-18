-- ELIS WEB STUDIO | Supabase schema
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  role text not null default 'customer' check (role in ('customer','admin')),
  created_at timestamptz not null default now()
);

create table if not exists public.templates (
  id text primary key,
  name text not null,
  category text not null,
  description text not null default '',
  price_label text not null default 'تماس بگیرید',
  active boolean not null default true,
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  customer_name text not null,
  contact text not null,
  order_type text not null,
  details text not null default '',
  template_id text references public.templates(id) on delete set null,
  status text not null default 'new' check (status in ('new','reviewing','in_progress','completed','cancelled')),
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
alter table public.templates enable row level security;
alter table public.orders enable row level security;

-- Public visitors see active templates; admins can also see inactive templates.
drop policy if exists "public read active templates" on public.templates;
drop policy if exists "admins manage templates" on public.templates;
drop policy if exists "read active templates or all as admin" on public.templates;
create policy "read active templates or all as admin" on public.templates
for select to anon, authenticated
using (active = true or exists (
  select 1 from public.profiles p
  where p.id = (select auth.uid()) and p.role = 'admin'
));
create policy "admins insert templates" on public.templates
for insert to authenticated
with check (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));
create policy "admins update templates" on public.templates
for update to authenticated
using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'))
with check (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));
create policy "admins delete templates" on public.templates
for delete to authenticated
using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));

drop policy if exists "customers create orders" on public.orders;
create policy "customers create orders" on public.orders for insert to anon, authenticated
with check (char_length(customer_name) between 2 and 100 and char_length(contact) between 7 and 30);

drop policy if exists "admins read and update orders" on public.orders;
drop policy if exists "admins read orders" on public.orders;
drop policy if exists "admins update orders" on public.orders;
drop policy if exists "admins delete orders" on public.orders;
create policy "admins read orders" on public.orders
for select to authenticated
using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));
create policy "admins update orders" on public.orders
for update to authenticated
using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'))
with check (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));
create policy "admins delete orders" on public.orders
for delete to authenticated
using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));

drop policy if exists "users read own profile" on public.profiles;
create policy "users read own profile" on public.profiles
for select to authenticated using (id=(select auth.uid()));

grant select on public.templates to anon, authenticated;
grant insert, update, delete on public.templates to authenticated;
grant insert on public.orders to anon, authenticated;
grant select, update, delete on public.orders to authenticated;
grant select on public.profiles to authenticated;

create index if not exists orders_template_id_idx on public.orders(template_id);

insert into public.templates(id,name,category,description,price_label,sort_order) values
('shop','فروشگاه نوا','shop','ویترین محصولات و دسته‌بندی کالاها','از ۲٬۹۰۰٬۰۰۰ تومان',1),
('company','شرکت آرتا','company','معرفی خدمات و نمونه‌کارها','از ۲٬۵۰۰٬۰۰۰ تومان',2),
('restaurant','کافه دارچین','restaurant','معرفی منو و اطلاعات تماس','از ۲٬۲۰۰٬۰۰۰ تومان',3),
('education','آکادمی مسیر','education','معرفی دوره‌ها و ثبت‌نام','از ۲٬۷۰۰٬۰۰۰ تومان',4),
('personal','پورتفولیو مینیمال','personal','رزومه و گالری پروژه‌ها','از ۱٬۸۰۰٬۰۰۰ تومان',5),
('shop2','مارکت سبز','shop','نمایش محصولات خوراکی و روزمره','از ۳٬۱۰۰٬۰۰۰ تومان',6)
on conflict (id) do nothing;

-- After creating the admin account in Supabase Authentication, insert its UUID:
-- insert into public.profiles(id,full_name,role)
-- values ('AUTH_USER_UUID','نام مدیر','admin')
-- on conflict (id) do update set role='admin', full_name=excluded.full_name;
