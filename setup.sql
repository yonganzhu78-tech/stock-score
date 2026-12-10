-- 个股三维打分：Supabase 建表脚本
-- 用法：Supabase 项目 → SQL Editor → New query → 粘贴全部内容 → 先把最后一段里的「在这里改成你的管理口令」改掉 → Run
-- 可以重复运行：已存在的表和数据不会被覆盖。

create extension if not exists pgcrypto with schema extensions;

-- 打分记录：每次打分一行
create table if not exists public.recs (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 40),
  code text not null default '' check (char_length(code) <= 12),
  mcap double precision,
  price double precision,
  qd text,
  d text,
  s smallint[] not null check (array_length(s, 1) = 3),
  note text not null default '' check (char_length(note) <= 500),
  author text not null default '' check (char_length(author) <= 20),
  ts bigint not null,
  et bigint
);

-- 目标市值：每家公司一行
create table if not exists public.targets (
  key text primary key check (char_length(key) <= 64),
  name text not null default '',
  code text not null default '',
  tm double precision not null,
  fm double precision,
  bm double precision,
  up double precision,
  dn double precision,
  author text not null default '',
  ts bigint
);

-- 权重与仓位规则：只有一行
create table if not exists public.config (
  id int primary key check (id = 1),
  w jsonb not null,
  bands jsonb not null,
  updated_at timestamptz not null default now()
);

-- 管理口令（加密保存，网页读不到）
create table if not exists public.admin_secret (
  id int primary key check (id = 1),
  pass_hash text not null
);

alter table public.recs enable row level security;
alter table public.targets enable row level security;
alter table public.config enable row level security;
alter table public.admin_secret enable row level security;

grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.recs, public.targets to anon, authenticated;
grant select on public.config to anon, authenticated;
revoke all on public.admin_secret from anon, authenticated;

-- 不用登录：任何人都能查看、新增、修改、删除打分记录和目标市值
drop policy if exists recs_all on public.recs;
create policy recs_all on public.recs for all to anon, authenticated using (true) with check (true);
drop policy if exists targets_all on public.targets;
create policy targets_all on public.targets for all to anon, authenticated using (true) with check (true);
-- 暂停（已卖出）：每家公司一行，删除这一行即恢复持有
create table if not exists public.pauses (
  key text primary key check (char_length(key) <= 64),
  name text not null default '',
  code text not null default '',
  price double precision,
  mcap double precision,
  ts bigint not null,
  author text not null default ''
);
alter table public.pauses enable row level security;
grant select, insert, update, delete on public.pauses to anon, authenticated;
drop policy if exists pauses_all on public.pauses;
create policy pauses_all on public.pauses for all to anon, authenticated using (true) with check (true);

-- 规则人人可看，但只能通过下面带口令的函数修改
drop policy if exists config_read on public.config;
create policy config_read on public.config for select to anon, authenticated using (true);

create or replace function public.save_config(p_pass text, p_w jsonb, p_bands jsonb)
returns void
language plpgsql
security definer
set search_path = public, extensions
as $$
begin
  if not exists (select 1 from public.admin_secret where id = 1 and pass_hash = extensions.crypt(p_pass, pass_hash)) then
    raise exception 'wrong passcode';
  end if;
  if jsonb_typeof(p_w) <> 'array' or jsonb_array_length(p_w) <> 3 or jsonb_typeof(p_bands) <> 'array' then
    raise exception 'bad config';
  end if;
  insert into public.config (id, w, bands, updated_at) values (1, p_w, p_bands, now())
  on conflict (id) do update set w = excluded.w, bands = excluded.bands, updated_at = now();
end $$;
revoke all on function public.save_config(text, jsonb, jsonb) from public;
grant execute on function public.save_config(text, jsonb, jsonb) to anon, authenticated;

-- 默认规则：均分 <4 → 0%，4 → 3%，5 → 6%，6 → 10%，7 → 13%，8 → 15%，9 → 20%，10 → 30%
insert into public.config (id, w, bands)
values (1, '[1,1,1]', '[[10,30],[9,20],[8,15],[7,13],[6,10],[5,6],[4,3],[0,0]]')
on conflict (id) do nothing;

-- 从 claude.ai 页面迁移过来的数据（只在表里还没有数据时写入）
insert into public.recs (name, code, mcap, price, qd, d, s, note, author, ts)
select * from (values
  ('科森科技','sh603626',153.87,27.73,'2026-12-04','2026-12-05',array[7,8,6]::smallint[],'','',1796397754714),
  ('飞天诚信','sz300386',51.25,12.26,'2026-12-04','2026-12-04',array[4,6,7]::smallint[],'','',1796387299313)
) v(name, code, mcap, price, qd, d, s, note, author, ts)
where not exists (select 1 from public.recs);

insert into public.targets (key, name, code, tm, fm, bm, up, dn, author, ts) values
  ('sh603626','科森科技','sh603626',300.05,100.02,153.87,95,35,'',1796397797899),
  ('sz300386','飞天诚信','sz300386',76.88,39.98,51.25,50,22,'',1796397313318)
on conflict (key) do nothing;

-- 管理口令：把引号里的文字改成你自己的口令再运行（改规则时要输入它）
insert into public.admin_secret (id, pass_hash)
values (1, extensions.crypt('在这里改成你的管理口令', extensions.gen_salt('bf')))
on conflict (id) do update set pass_hash = excluded.pass_hash;
