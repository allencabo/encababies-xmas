alter table public.items add column if not exists note text not null default '';

drop view if exists public.items_public;
create view public.items_public as
  select id, kid_id, label, url, note, added_by, (claimed_by is not null) as claimed, created_at
  from public.items;
revoke all on public.items_public from anon, authenticated;
grant select on public.items_public to anon;

drop function if exists public.add_item(text,text,text,text,text);
drop function if exists public.update_item(uuid,text,text,text,text);

create function public.add_item(p_kid text, p_label text, p_url text, p_note text, p_who text, p_pw text) returns uuid
language plpgsql security definer set search_path = public, extensions as $$
declare new_id uuid;
begin
  if not check_adult(p_who,p_pw) then raise exception 'not allowed'; end if;
  if length(trim(p_label)) = 0 or length(p_label) > 40 then raise exception 'bad label'; end if;
  if length(coalesce(p_url,'')) > 600 or (coalesce(p_url,'') <> '' and p_url !~* '^https?://') then raise exception 'bad url'; end if;
  if length(coalesce(p_note,'')) > 120 then raise exception 'bad note'; end if;
  insert into items(kid_id,label,url,note,added_by) values (p_kid, trim(p_label), coalesce(p_url,''), trim(coalesce(p_note,'')), p_who) returning id into new_id;
  return new_id;
end $$;

create function public.update_item(p_id uuid, p_label text, p_url text, p_note text, p_who text, p_pw text) returns boolean
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not check_adult(p_who,p_pw) then raise exception 'not allowed'; end if;
  if length(trim(p_label)) = 0 or length(p_label) > 40 then raise exception 'bad label'; end if;
  if length(coalesce(p_url,'')) > 600 or (coalesce(p_url,'') <> '' and p_url !~* '^https?://') then raise exception 'bad url'; end if;
  if length(coalesce(p_note,'')) > 120 then raise exception 'bad note'; end if;
  update items set label=trim(p_label), url=coalesce(p_url,''), note=trim(coalesce(p_note,'')) where id=p_id and (added_by=p_who or p_who='Allen');
  return found;
end $$;

revoke all on function public.add_item(text,text,text,text,text,text), public.update_item(uuid,text,text,text,text,text) from public;
grant execute on function public.add_item(text,text,text,text,text,text), public.update_item(uuid,text,text,text,text,text) to anon;
