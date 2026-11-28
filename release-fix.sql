create or replace function public.release_item(p_id uuid, p_who text, p_pw text) returns boolean
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not check_adult(p_who,p_pw) then raise exception 'not allowed'; end if;
  update items set claimed_by=null where id=p_id and claimed_by=p_who;
  return found;
end $$;
