-- Run each numbered piece separately.
-- 1
create table if not exists public.events (id bigint generated always as identity primary key, kind text not null, item_id uuid, kid_id text, label text, by_who text, for_who text, created_at timestamptz not null default now());
alter table public.events enable row level security;
revoke all on public.events from anon, authenticated;
alter table public.adults add column if not exists last_seen timestamptz not null default now();
-- 2
create or replace function public.ev_added() returns trigger language plpgsql security definer set search_path = public as $$ begin insert into events(kind,item_id,kid_id,label,by_who) values ('added',new.id,new.kid_id,new.label,new.added_by); return new; end $$;
drop trigger if exists ev_added_t on public.items;
create trigger ev_added_t after insert on public.items for each row execute function public.ev_added();
-- 3
create or replace function public.ev_edited() returns trigger language plpgsql security definer set search_path = public as $$ begin if new.claimed_by is not null then insert into events(kind,item_id,kid_id,label,by_who,for_who) values ('edited',new.id,new.kid_id,new.label,new.added_by,new.claimed_by); end if; return new; end $$;
drop trigger if exists ev_edited_t on public.items;
create trigger ev_edited_t after update of label,url,note on public.items for each row when (old.label is distinct from new.label or old.url is distinct from new.url or old.note is distinct from new.note) execute function public.ev_edited();
-- 4
create or replace function public.my_notifications(p_who text, p_pw text) returns table(id bigint, kind text, kid_id text, label text, created_at timestamptz, unread boolean) language plpgsql security definer set search_path = public, extensions as $$ declare seen timestamptz; begin if not check_adult(p_who,p_pw) then raise exception 'not allowed'; end if; select a.last_seen into seen from adults a where a.name = p_who; return query select e.id, e.kind, e.kid_id, e.label, e.created_at, (e.created_at > seen) from events e where e.created_at > now() - interval '30 days' and ((e.kind = 'added' and e.by_who is distinct from p_who) or (e.kind = 'edited' and e.for_who = p_who and e.by_who is distinct from p_who)) order by e.created_at desc limit 40; end $$;
-- 5
create or replace function public.mark_seen(p_who text, p_pw text) returns boolean language plpgsql security definer set search_path = public, extensions as $$ begin if not check_adult(p_who,p_pw) then raise exception 'not allowed'; end if; update adults set last_seen = now() where name = p_who; return true; end $$;
revoke all on function public.my_notifications(text,text), public.mark_seen(text,text) from public;
grant execute on function public.my_notifications(text,text), public.mark_seen(text,text) to anon;

-- 6
create table if not exists public.event_reads (who text not null, event_id bigint not null, primary key (who, event_id));
alter table public.event_reads enable row level security;
revoke all on public.event_reads from anon, authenticated;
-- 7
create or replace function public.mark_read(p_id bigint, p_who text, p_pw text) returns boolean language plpgsql security definer set search_path = public, extensions as $$ begin if not check_adult(p_who,p_pw) then raise exception 'not allowed'; end if; insert into event_reads(who,event_id) values (p_who,p_id) on conflict do nothing; return true; end $$;
revoke all on function public.mark_read(bigint,text,text) from public;
grant execute on function public.mark_read(bigint,text,text) to anon;
-- 8
create or replace function public.my_notifications(p_who text, p_pw text) returns table(id bigint, kind text, kid_id text, label text, created_at timestamptz, unread boolean) language plpgsql security definer set search_path = public, extensions as $$ declare seen timestamptz; begin if not check_adult(p_who,p_pw) then raise exception 'not allowed'; end if; select a.last_seen into seen from adults a where a.name = p_who; return query select e.id, e.kind, e.kid_id, e.label, e.created_at, (e.created_at > seen and not exists (select 1 from event_reads r where r.who = p_who and r.event_id = e.id)) from events e where e.created_at > now() - interval '30 days' and ((e.kind = 'added' and e.by_who is distinct from p_who) or (e.kind = 'edited' and e.for_who = p_who and e.by_who is distinct from p_who)) order by e.created_at desc limit 40; end $$;
-- Mark unread support (run separately, replaces earlier mark_seen)
-- 9
create or replace function public.mark_unread(p_id bigint, p_who text, p_pw text) returns boolean language plpgsql security definer set search_path = public, extensions as $$ begin if not check_adult(p_who,p_pw) then raise exception 'not allowed'; end if; delete from event_reads where who = p_who and event_id = p_id; return true; end $$;
revoke all on function public.mark_unread(bigint,text,text) from public;
grant execute on function public.mark_unread(bigint,text,text) to anon;
-- 10
create or replace function public.mark_seen(p_who text, p_pw text) returns boolean language plpgsql security definer set search_path = public, extensions as $$ begin if not check_adult(p_who,p_pw) then raise exception 'not allowed'; end if; insert into event_reads(who,event_id) select p_who, e.id from events e where e.created_at > now() - interval '30 days' on conflict do nothing; return true; end $$;
