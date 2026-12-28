-- Τρέξε το ΜΕΤΑ το schema.sql, μία φορά
alter table profiles add bio text, add is_bot boolean not null default false, add dm_followed_only boolean not null default false;
revoke update on profiles from anon, authenticated;
grant update(bio,dm_followed_only) on profiles to authenticated;
create policy u on profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());
alter table posts add is_story boolean not null default false, add source_url text unique, add credit text;
alter policy r on posts using(not is_story or created_at > now() - interval '24 hours');
alter table comments add parent_id bigint references comments on delete cascade;
alter policy i on messages with check(sender=auth.uid() and exists(select 1 from profiles p where p.id=receiver
 and (not p.dm_followed_only or exists(select 1 from follows f where f.follower=p.id and f.followed=auth.uid()))));

create table notifications(id bigint generated always as identity primary key,
 user_id uuid not null references profiles on delete cascade, actor uuid not null references profiles on delete cascade,
 kind text not null, created_at timestamptz default now());
alter table notifications enable row level security;
create policy r on notifications for select to authenticated using(user_id=auth.uid());
create function notify() returns trigger language plpgsql security definer set search_path=public as $$
declare t uuid; a uuid;
begin
 if tg_table_name='follows' then t:=new.followed; a:=new.follower;
 else select user_id into t from posts where id=new.post_id; a:=new.user_id; end if;
 if t<>a then insert into notifications(user_id,actor,kind) values(t,a,tg_table_name); end if;
 return new;
end $$;
create trigger n after insert on likes for each row execute function notify();
create trigger n after insert on comments for each row execute function notify();
create trigger n after insert on follows for each row execute function notify();
