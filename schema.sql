create table profiles(id uuid primary key references auth.users on delete cascade,
 username text unique not null check (username ~ '^[a-z0-9_.]{3,20}$'));
create table posts(id bigint generated always as identity primary key,
 user_id uuid not null default auth.uid() references profiles on delete cascade,
 body text, media_url text, media_type text, created_at timestamptz default now());
create table likes(post_id bigint references posts on delete cascade,
 user_id uuid default auth.uid() references profiles on delete cascade, primary key(post_id,user_id));
create table comments(id bigint generated always as identity primary key,
 post_id bigint not null references posts on delete cascade,
 user_id uuid not null default auth.uid() references profiles on delete cascade,
 body text not null, created_at timestamptz default now());
create table follows(follower uuid default auth.uid() references profiles on delete cascade,
 followed uuid references profiles on delete cascade, primary key(follower,followed));
create table messages(id bigint generated always as identity primary key,
 sender uuid not null default auth.uid() references profiles on delete cascade,
 receiver uuid not null references profiles on delete cascade,
 body text not null, created_at timestamptz default now());

create function new_user() returns trigger language plpgsql security definer set search_path=public as $$
begin insert into profiles values(new.id, new.raw_user_meta_data->>'username'); return new; end $$;
create trigger on_signup after insert on auth.users for each row execute function new_user();

alter table profiles enable row level security;
alter table posts enable row level security;
alter table likes enable row level security;
alter table comments enable row level security;
alter table follows enable row level security;
alter table messages enable row level security;

create policy r on profiles for select to authenticated using(true);
create policy r on posts for select to authenticated using(true);
create policy i on posts for insert to authenticated with check(user_id=auth.uid());
create policy d on posts for delete to authenticated using(user_id=auth.uid());
create policy r on likes for select to authenticated using(true);
create policy i on likes for insert to authenticated with check(user_id=auth.uid());
create policy d on likes for delete to authenticated using(user_id=auth.uid());
create policy r on comments for select to authenticated using(true);
create policy i on comments for insert to authenticated with check(user_id=auth.uid());
create policy r on follows for select to authenticated using(true);
create policy i on follows for insert to authenticated with check(follower=auth.uid());
create policy d on follows for delete to authenticated using(follower=auth.uid());
create policy r on messages for select to authenticated using(auth.uid() in (sender,receiver));
create policy i on messages for insert to authenticated with check(sender=auth.uid());

alter publication supabase_realtime add table messages;
insert into storage.buckets(id,name,public) values('media','media',true);
create policy up on storage.objects for insert to authenticated
 with check(bucket_id='media' and (storage.foldername(name))[1]=auth.uid()::text);
