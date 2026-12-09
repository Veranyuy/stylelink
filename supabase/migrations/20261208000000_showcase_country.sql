-- ============================================================================
-- StyleLink — visual showcase, country readiness, privacy & lead fees
-- ============================================================================
-- Apply AFTER 20261109000000_launch_readiness.sql.
--
-- Adds:
--   * country_code on profiles/providers/bookings (CM default, GH supported)
--   * one active showcase post per provider, linked to a priced service
--   * post likes and saved posts with authoritative like counts
--   * a public showcase image bucket with owner-only writes
--   * post-completion lead fees and provider visibility pause until settled
--   * booking contact unlock only after the provider accepts
-- ============================================================================

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- 0. Country helpers
-- ---------------------------------------------------------------------------
create or replace function public.country_currency(p_country text)
returns text
language sql
immutable
as $$
  select case upper(coalesce(p_country, 'CM'))
    when 'GH' then 'GHS'
    else 'FCFA'
  end;
$$;

create or replace function public.country_dial_code(p_country text)
returns text
language sql
immutable
as $$
  select case upper(coalesce(p_country, 'CM'))
    when 'GH' then '+233'
    else '+237'
  end;
$$;

create or replace function public.country_lead_fee(p_country text)
returns integer
language sql
immutable
as $$
  select case upper(coalesce(p_country, 'CM'))
    when 'GH' then 3
    else 100
  end;
$$;

grant execute on function public.country_currency(text) to anon, authenticated;
grant execute on function public.country_dial_code(text) to anon, authenticated;
grant execute on function public.country_lead_fee(text) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 1. Country columns
-- ---------------------------------------------------------------------------
alter table public.profiles
  add column if not exists country_code text not null default 'CM';
alter table public.providers
  add column if not exists country_code text not null default 'CM';
alter table public.bookings
  add column if not exists country_code text not null default 'CM';

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.profiles'::regclass
      and conname = 'profiles_country_code_check'
  ) then
    alter table public.profiles
      add constraint profiles_country_code_check
      check (country_code in ('CM', 'GH'));
  end if;

  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.providers'::regclass
      and conname = 'providers_country_code_check'
  ) then
    alter table public.providers
      add constraint providers_country_code_check
      check (country_code in ('CM', 'GH'));
  end if;

  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.bookings'::regclass
      and conname = 'bookings_country_code_check'
  ) then
    alter table public.bookings
      add constraint bookings_country_code_check
      check (country_code in ('CM', 'GH'));
  end if;
end $$;

-- Backfill providers/bookings from the owning profile/provider.
update public.providers p
set country_code = pr.country_code
from public.profiles pr
where p.user_id = pr.id
  and pr.country_code in ('CM', 'GH');

update public.bookings b
set country_code = p.country_code
from public.providers p
where b.provider_id = p.id
  and p.country_code in ('CM', 'GH');

create index if not exists providers_country_city_idx
  on public.providers (country_code, city);
create index if not exists bookings_country_idx
  on public.bookings (country_code, created_at desc);

-- Keep provider country aligned with the account on creation.
create or replace function public.set_provider_country()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  account_country text;
begin
  select country_code into account_country
  from public.profiles
  where id = new.user_id;

  if account_country in ('CM', 'GH') then
    new.country_code := account_country;
  else
    new.country_code := coalesce(new.country_code, 'CM');
  end if;
  return new;
end;
$$;

drop trigger if exists on_provider_country on public.providers;
create trigger on_provider_country
  before insert on public.providers
  for each row execute procedure public.set_provider_country();

-- Bookings inherit the provider's country, never a browser-supplied value.
create or replace function public.set_booking_country()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  select country_code into new.country_code
  from public.providers
  where id = new.provider_id;

  new.country_code := coalesce(new.country_code, 'CM');
  return new;
end;
$$;

drop trigger if exists on_booking_country on public.bookings;
create trigger on_booking_country
  before insert or update of provider_id on public.bookings
  for each row execute procedure public.set_booking_country();

-- Copy the signup country into the profile after handle_new_user() has run.
create or replace function public.set_signup_country()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  requested text := upper(coalesce(new.raw_user_meta_data ->> 'country_code', 'CM'));
begin
  if requested not in ('CM', 'GH') then
    requested := 'CM';
  end if;

  update public.profiles
  set country_code = requested
  where id = new.id;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created_country on auth.users;
create trigger on_auth_user_created_country
  after insert on auth.users
  for each row execute procedure public.set_signup_country();

-- Country remains user-editable; all other private contact fields stay private.
grant update (country_code) on public.profiles to authenticated;

-- ---------------------------------------------------------------------------
-- 2. One-slot showcase posts
-- ---------------------------------------------------------------------------
create table if not exists public.showcase_posts (
  id           uuid primary key default gen_random_uuid(),
  provider_id  uuid not null unique
                 references public.providers (id) on delete cascade,
  service_id   uuid not null
                 references public.services (id) on delete cascade,
  country_code text not null default 'CM'
                 check (country_code in ('CM', 'GH')),
  category     text not null,
  image_url    text not null,
  storage_path text not null,
  caption      text check (char_length(caption) <= 140),
  likes_count  integer not null default 0 check (likes_count >= 0),
  created_at   timestamptz not null default now()
);

create index if not exists showcase_country_created_idx
  on public.showcase_posts (country_code, created_at desc);
create index if not exists showcase_category_idx
  on public.showcase_posts (country_code, category, created_at desc);
create index if not exists showcase_service_idx
  on public.showcase_posts (service_id);

alter table public.showcase_posts enable row level security;

drop policy if exists "showcase posts are publicly readable" on public.showcase_posts;
create policy "showcase posts are publicly readable"
  on public.showcase_posts for select
  to anon, authenticated
  using (
    public.provider_is_visible(provider_id)
    or exists (
      select 1 from public.providers p
      where p.id = showcase_posts.provider_id and p.user_id = auth.uid()
    )
  );

-- Writes are RPC-only: the client cannot forge likes_count or swap providers.
revoke insert, update, delete on public.showcase_posts from anon, authenticated;
grant select on public.showcase_posts to anon, authenticated;

create table if not exists public.post_likes (
  user_id    uuid not null references public.profiles (id) on delete cascade,
  post_id    uuid not null references public.showcase_posts (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);

create index if not exists post_likes_post_idx on public.post_likes (post_id);
alter table public.post_likes enable row level security;

drop policy if exists "users read their own likes" on public.post_likes;
create policy "users read their own likes"
  on public.post_likes for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "users like posts" on public.post_likes;
create policy "users like posts"
  on public.post_likes for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "users unlike posts" on public.post_likes;
create policy "users unlike posts"
  on public.post_likes for delete to authenticated
  using (auth.uid() = user_id);

grant select, insert, delete on public.post_likes to authenticated;

create table if not exists public.saved_posts (
  user_id    uuid not null references public.profiles (id) on delete cascade,
  post_id    uuid not null references public.showcase_posts (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);

create index if not exists saved_posts_user_idx
  on public.saved_posts (user_id, created_at desc);
alter table public.saved_posts enable row level security;

drop policy if exists "users read their saved posts" on public.saved_posts;
create policy "users read their saved posts"
  on public.saved_posts for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "users save posts" on public.saved_posts;
create policy "users save posts"
  on public.saved_posts for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "users unsave posts" on public.saved_posts;
create policy "users unsave posts"
  on public.saved_posts for delete to authenticated
  using (auth.uid() = user_id);

grant select, insert, delete on public.saved_posts to authenticated;

-- Recompute from the authoritative relation, so duplicate taps cannot drift.
create or replace function public.sync_showcase_like_count()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  target uuid := coalesce(new.post_id, old.post_id);
begin
  if tg_op = 'DELETE' and not exists (
    select 1 from public.showcase_posts where id = target
  ) then
    return old;
  end if;

  update public.showcase_posts
  set likes_count = (
    select count(*)::integer from public.post_likes where post_id = target
  )
  where id = target;

  return coalesce(new, old);
end;
$$;

drop trigger if exists on_post_like_change on public.post_likes;
create trigger on_post_like_change
  after insert or delete on public.post_likes
  for each row execute procedure public.sync_showcase_like_count();

-- Atomic replacement of the provider's single spotlight. Old likes are cleared
-- because the post content has changed.
create or replace function public.publish_showcase_post(
  p_service_id uuid,
  p_country_code text,
  p_category text,
  p_image_url text,
  p_storage_path text,
  p_caption text default null
)
returns public.showcase_posts
language plpgsql
security definer set search_path = public
as $$
declare
  uid uuid := auth.uid();
  v_provider public.providers;
  v_post public.showcase_posts;
  v_country text := upper(coalesce(p_country_code, 'CM'));
begin
  if uid is null then raise exception 'Not authenticated'; end if;

  select * into v_provider
  from public.providers
  where user_id = uid;

  if not found then raise exception 'Provider profile not found'; end if;
  if v_country not in ('CM', 'GH') then
    raise exception 'Unsupported country code';
  end if;
  if v_provider.country_code <> v_country then
    raise exception 'Showcase country must match your provider country';
  end if;
  if p_category is null or trim(p_category) = '' then
    raise exception 'Choose a showcase category';
  end if;
  if p_image_url is null or p_image_url = ''
     or p_storage_path is null or p_storage_path = '' then
    raise exception 'A showcase image is required';
  end if;
  if p_storage_path not like (uid::text || '/%') then
    raise exception 'Invalid showcase storage path';
  end if;
  if not exists (
    select 1 from public.services s
    where s.id = p_service_id
      and s.provider_id = v_provider.id
      and s.is_active
  ) then
    raise exception 'Choose one of your active services';
  end if;
  if char_length(coalesce(p_caption, '')) > 140 then
    raise exception 'Caption must be 140 characters or fewer';
  end if;

  delete from public.post_likes
  where post_id in (
    select id from public.showcase_posts where provider_id = v_provider.id
  );

  insert into public.showcase_posts (
    provider_id, service_id, country_code, category,
    image_url, storage_path, caption, likes_count
  ) values (
    v_provider.id, p_service_id, v_country, trim(p_category),
    p_image_url, p_storage_path,
    nullif(trim(coalesce(p_caption, '')), ''), 0
  )
  on conflict (provider_id) do update set
    service_id   = excluded.service_id,
    country_code = excluded.country_code,
    category     = excluded.category,
    image_url    = excluded.image_url,
    storage_path = excluded.storage_path,
    caption      = excluded.caption,
    likes_count  = 0,
    created_at   = now()
  returning * into v_post;

  return v_post;
end;
$$;

revoke execute on function public.publish_showcase_post(uuid, text, text, text, text, text)
  from public, anon;
grant execute on function public.publish_showcase_post(uuid, text, text, text, text, text)
  to authenticated;

create or replace function public.delete_showcase_post(p_post_id uuid)
returns text
language plpgsql
security definer set search_path = public
as $$
declare
  uid uuid := auth.uid();
  v_path text;
begin
  if uid is null then raise exception 'Not authenticated'; end if;

  select sp.storage_path into v_path
  from public.showcase_posts sp
  join public.providers p on p.id = sp.provider_id
  where sp.id = p_post_id and p.user_id = uid;

  if v_path is null then raise exception 'Showcase post not found'; end if;

  delete from public.showcase_posts where id = p_post_id;
  return v_path;
end;
$$;

revoke execute on function public.delete_showcase_post(uuid) from public, anon;
grant execute on function public.delete_showcase_post(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 3. Post-session lead fee + visibility pause
-- ---------------------------------------------------------------------------
create table if not exists public.lead_fees (
  id                 uuid primary key default gen_random_uuid(),
  provider_id        uuid not null references public.providers (id) on delete cascade,
  booking_id         uuid not null unique references public.bookings (id) on delete cascade,
  country_code       text not null check (country_code in ('CM', 'GH')),
  amount             integer not null check (amount > 0),
  currency           text not null,
  status             text not null default 'unpaid'
                       check (status in ('unpaid', 'paid', 'waived')),
  paystack_reference text unique,
  created_at         timestamptz not null default now(),
  paid_at            timestamptz
);

create index if not exists lead_fees_provider_status_idx
  on public.lead_fees (provider_id, status, created_at desc);

alter table public.lead_fees enable row level security;

drop policy if exists "providers read their own lead fees" on public.lead_fees;
create policy "providers read their own lead fees"
  on public.lead_fees for select to authenticated
  using (
    exists (
      select 1 from public.providers p
      where p.id = lead_fees.provider_id and p.user_id = auth.uid()
    )
  );

revoke insert, update, delete on public.lead_fees from anon, authenticated;
grant select on public.lead_fees to authenticated;

-- A provider changing country in the profile editor must not stay stranded in
-- the old country's directory or feed. Existing bookings keep their historical
-- country; the live provider row and spotlight follow the account.
create or replace function public.sync_provider_country_from_profile()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  update public.providers
  set country_code = new.country_code
  where user_id = new.id and country_code <> new.country_code;

  update public.showcase_posts sp
  set country_code = new.country_code
  from public.providers p
  where p.id = sp.provider_id
    and p.user_id = new.id
    and sp.country_code <> new.country_code;

  return new;
end;
$$;

drop trigger if exists on_profile_country_change on public.profiles;
create trigger on_profile_country_change
  after update of country_code on public.profiles
  for each row
  when (old.country_code is distinct from new.country_code)
  execute procedure public.sync_provider_country_from_profile();

create or replace function public.record_completed_session_lead_fee()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  insert into public.lead_fees (
    provider_id, booking_id, country_code, amount, currency, status
  ) values (
    new.provider_id,
    new.id,
    new.country_code,
    public.country_lead_fee(new.country_code),
    public.country_currency(new.country_code),
    'unpaid'
  )
  on conflict (booking_id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_booking_completed_lead_fee on public.bookings;
create trigger on_booking_completed_lead_fee
  after update of status on public.bookings
  for each row
  when (new.status = 'completed' and old.status is distinct from 'completed')
  execute procedure public.record_completed_session_lead_fee();

-- A shop with an unpaid completed-session fee stops appearing and cannot be
-- booked until the fee is settled. Existing providers are unaffected until
-- their first post-migration completion.
create or replace function public.provider_is_visible(p_provider_id uuid)
returns boolean
language sql
stable
security definer set search_path = public
as $$
  select exists (
    select 1
    from public.providers p
    join public.services s on s.provider_id = p.id and s.is_active
    where p.id = p_provider_id
      and p.is_available
      and not exists (
        select 1 from public.lead_fees lf
        where lf.provider_id = p.id and lf.status = 'unpaid'
      )
    limit 1
  );
$$;

revoke execute on function public.provider_is_visible(uuid) from public;
grant execute on function public.provider_is_visible(uuid) to anon, authenticated;

-- Only the counterpart's phone is returned, and only after acceptance.
create or replace function public.get_booking_contacts(p_booking_id uuid)
returns table(phone_number text, display_name text, counterpart_role text)
language plpgsql
security definer set search_path = public
as $$
declare
  uid uuid := auth.uid();
  b public.bookings;
  v_provider public.providers;
begin
  if uid is null then raise exception 'Not authenticated'; end if;

  select * into b from public.bookings where id = p_booking_id;
  if not found then raise exception 'Booking not found'; end if;

  select * into v_provider from public.providers where id = b.provider_id;
  if not found then raise exception 'Provider not found'; end if;

  if b.status not in ('confirmed', 'arrived', 'in_progress', 'completed') then
    raise exception 'Contact details unlock after the provider confirms';
  end if;

  if uid = b.client_id then
    return query
      select pr.phone_number, pr.full_name, 'provider'::text
      from public.profiles pr
      where pr.id = v_provider.user_id;
  elsif uid = v_provider.user_id then
    return query
      select pr.phone_number, pr.full_name, 'client'::text
      from public.profiles pr
      where pr.id = b.client_id;
  else
    raise exception 'You do not own this booking';
  end if;
end;
$$;

revoke execute on function public.get_booking_contacts(uuid) from public, anon;
grant execute on function public.get_booking_contacts(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 4. Showcase storage
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('showcase_posts', 'showcase_posts', true)
on conflict (id) do nothing;

drop policy if exists "showcase images are publicly readable" on storage.objects;
create policy "showcase images are publicly readable"
  on storage.objects for select
  using (bucket_id = 'showcase_posts');

drop policy if exists "providers upload their own showcase image" on storage.objects;
create policy "providers upload their own showcase image"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'showcase_posts'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "providers update their own showcase image" on storage.objects;
create policy "providers update their own showcase image"
  on storage.objects for update to authenticated
  using (bucket_id = 'showcase_posts' and owner = auth.uid())
  with check (
    bucket_id = 'showcase_posts'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "providers delete their own showcase image" on storage.objects;
create policy "providers delete their own showcase image"
  on storage.objects for delete to authenticated
  using (bucket_id = 'showcase_posts' and owner = auth.uid());

-- ---------------------------------------------------------------------------
-- 5. Realtime + API cache
-- ---------------------------------------------------------------------------
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'showcase_posts'
  ) then
    alter publication supabase_realtime add table public.showcase_posts;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'post_likes'
  ) then
    alter publication supabase_realtime add table public.post_likes;
  end if;
end $$;

notify pgrst, 'reload schema';
