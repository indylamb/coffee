-- Coffee: people, friendships, posts and their photos/videos.
-- Privacy rule: you see your own things, and a friend's published post only if
-- it's for all their friends or you're one of the few they picked.

-- People ---------------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  name text not null default '' check (char_length(name) <= 80),
  -- Short code friends can type to find you, like "maple-4821".
  handle text not null unique,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

-- Every new account gets a profile with a random handle; the app asks for a name.
create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  words text[] := array['maple','cedar','birch','clover','fern','harbor','meadow','pebble','river','willow','juniper','hazel','linen','amber','sparrow','thistle'];
  candidate text;
begin
  loop
    candidate := words[1 + floor(random() * array_length(words, 1))::int] || '-' || lpad(floor(random() * 10000)::int::text, 4, '0');
    exit when not exists (select 1 from public.profiles where handle = candidate);
  end loop;
  insert into public.profiles (id, handle) values (new.id, candidate);
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Friendships -------------------------------------------------------------------

create table public.friendships (
  requester uuid not null references public.profiles (id) on delete cascade,
  addressee uuid not null references public.profiles (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  primary key (requester, addressee),
  check (requester <> addressee)
);

create index friendships_addressee_idx on public.friendships (addressee);

alter table public.friendships enable row level security;

create function public.are_friends(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.friendships f
    where f.status = 'accepted'
      and ((f.requester = a and f.addressee = b) or (f.requester = b and f.addressee = a))
  );
$$;

create policy "See your own friendships and requests"
  on public.friendships for select to authenticated
  using ((select auth.uid()) in (requester, addressee));

create policy "Accept a request sent to you"
  on public.friendships for update to authenticated
  using (addressee = (select auth.uid()))
  with check (addressee = (select auth.uid()) and status = 'accepted');

create policy "Remove a friend or a request"
  on public.friendships for delete to authenticated
  using ((select auth.uid()) in (requester, addressee));

-- Asking is done through request_friend so that two people asking each other
-- become friends instead of leaving two crossed requests.
create function public.request_friend(target uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null or target = me then
    raise exception 'not allowed';
  end if;
  if public.are_friends(me, target) then
    return 'friends';
  end if;
  update public.friendships set status = 'accepted'
    where requester = target and addressee = me and status = 'pending';
  if found then
    return 'friends';
  end if;
  insert into public.friendships (requester, addressee) values (me, target)
    on conflict do nothing;
  return 'requested';
end;
$$;

-- Profiles are visible to yourself and to anyone you're connected to (friends or requests).
create policy "See yourself and people in your circle"
  on public.profiles for select to authenticated
  using (
    id = (select auth.uid())
    or exists (
      select 1 from public.friendships f
      where (f.requester = (select auth.uid()) and f.addressee = profiles.id)
         or (f.addressee = (select auth.uid()) and f.requester = profiles.id)
    )
  );

create policy "Change your own name"
  on public.profiles for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- Finding someone new: exact handle, or a name match of three letters or more.
-- Returns only names and handles, ten at most.
create function public.find_people(query text)
returns table (id uuid, name text, handle text)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.name, p.handle
  from public.profiles p
  where auth.uid() is not null
    and p.id <> auth.uid()
    and p.name <> ''
    and (
      lower(p.handle) = lower(trim(query))
      or (char_length(trim(query)) >= 3 and p.name ilike '%' || trim(query) || '%')
    )
  order by (lower(p.handle) = lower(trim(query))) desc, p.name
  limit 10;
$$;

-- Posts ---------------------------------------------------------------------------

create table public.posts (
  id uuid primary key,
  author_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  title text not null default '',
  -- The board, exactly as the app lays it out (an array of blocks).
  blocks jsonb not null default '[]'::jsonb,
  status text not null default 'draft' check (status in ('draft', 'published')),
  -- Null means all your friends; otherwise only these people.
  audience uuid[],
  date timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index posts_author_idx on public.posts (author_id, date desc);

alter table public.posts enable row level security;

create policy "Read your own posts and friends' posts meant for you"
  on public.posts for select to authenticated
  using (
    author_id = (select auth.uid())
    or (
      status = 'published'
      and public.are_friends(author_id, (select auth.uid()))
      and (audience is null or (select auth.uid()) = any (audience))
    )
  );

create policy "Write your own posts"
  on public.posts for insert to authenticated
  with check (author_id = (select auth.uid()));

create policy "Change your own posts"
  on public.posts for update to authenticated
  using (author_id = (select auth.uid()))
  with check (author_id = (select auth.uid()));

create policy "Delete your own posts"
  on public.posts for delete to authenticated
  using (author_id = (select auth.uid()));

-- Photos and videos -------------------------------------------------------------------
-- Files live at media/<author id>/<file name>. You can always reach your own folder;
-- you can read someone else's file only if a post you're allowed to read uses it.

insert into storage.buckets (id, name, public) values ('media', 'media', false)
  on conflict (id) do nothing;

create policy "Upload to your own folder"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'media' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "Replace files in your own folder"
  on storage.objects for update to authenticated
  using (bucket_id = 'media' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "Delete files in your own folder"
  on storage.objects for delete to authenticated
  using (bucket_id = 'media' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "Read your files and files in posts you can read"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'media'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or exists (
        select 1 from public.posts p
        where p.author_id::text = (storage.foldername(objects.name))[1]
          and p.blocks @> jsonb_build_array(jsonb_build_object('mediaFile', storage.filename(objects.name)))
      )
    )
  );

revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.are_friends(uuid, uuid) from public, anon;
revoke execute on function public.request_friend(uuid) from public, anon;
revoke execute on function public.find_people(text) from public, anon;
grant execute on function public.are_friends(uuid, uuid) to authenticated;
grant execute on function public.request_friend(uuid) to authenticated;
grant execute on function public.find_people(text) to authenticated;
