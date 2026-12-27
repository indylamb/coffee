-- Privacy check for Coffee. Paste into the Supabase SQL editor and run.
-- It makes three pretend people (Ann, Ben, Cat), tries the rules, shows the results,
-- then undoes everything (nothing is kept). Every row should say "ok".
begin;
create temp table r(check_name text, got text, expected text) on commit drop;
grant all on r to authenticated;

insert into auth.users (id, email, aud, role) values
 ('00000000-0000-0000-0000-00000000000a','a@test.dev','authenticated','authenticated'),
 ('00000000-0000-0000-0000-00000000000b','b@test.dev','authenticated','authenticated'),
 ('00000000-0000-0000-0000-00000000000c','c@test.dev','authenticated','authenticated');
update public.profiles set name = case id::text
  when '00000000-0000-0000-0000-00000000000a' then 'Ann'
  when '00000000-0000-0000-0000-00000000000b' then 'Ben' else 'Cat' end
  where id::text like '00000000-0000-0000-0000-00000000000_';

set local role authenticated;

-- Ann writes: one post for all friends, one just for Cat, and a draft.
select set_config('request.jwt.claims','{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}',true);
insert into public.posts (id,title,status,blocks) values ('10000000-0000-0000-0000-000000000001','all','published','[{"mediaFile":"x.jpg"}]');
insert into public.posts (id,title,status,audience) values ('10000000-0000-0000-0000-000000000002','justCat','published','{00000000-0000-0000-0000-00000000000c}');
insert into public.posts (id,title,status) values ('10000000-0000-0000-0000-000000000003','draft','draft');
insert into r select 'Ann asks Ben', public.request_friend('00000000-0000-0000-0000-00000000000b'), 'requested';
insert into r select 'Ann asks Cat', public.request_friend('00000000-0000-0000-0000-00000000000c'), 'requested';
insert into r select 'Ann finds Ben by name', coalesce(string_agg(name, ','), ''), 'Ben' from public.find_people('ben');

-- Ben, before and after accepting.
select set_config('request.jwt.claims','{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}',true);
insert into r select 'Ben sees posts before accepting', count(*)::text, '0' from public.posts;
insert into r select 'Ben sees Ann (she asked)', coalesce(string_agg(name, ',' order by name), ''), 'Ann,Ben' from public.profiles;
update public.friendships set status = 'accepted' where requester = '00000000-0000-0000-0000-00000000000a';
insert into r select 'Ben sees after accepting', coalesce(string_agg(title, ','), ''), 'all' from public.posts;
update public.posts set title = 'changed by Ben';

-- Cat asks Ann back, which makes them friends.
select set_config('request.jwt.claims','{"sub":"00000000-0000-0000-0000-00000000000c","role":"authenticated"}',true);
insert into r select 'Cat asks Ann back', public.request_friend('00000000-0000-0000-0000-00000000000a'), 'friends';
insert into r select 'Cat sees', coalesce(string_agg(title, ',' order by title), ''), 'all,justCat' from public.posts;
insert into r select 'Cat does not see Ben', coalesce(string_agg(name, ',' order by name), ''), 'Ann,Cat' from public.profiles;

reset role;
insert into r select 'Ben could not change Ann''s posts', string_agg(title, ',' order by title), 'all,draft,justCat'
  from public.posts where id::text like '10000000-0000-0000-0000-00000000000_';

select check_name, got, expected, case when got = expected then 'ok' else 'PROBLEM' end as result from r;
rollback;
