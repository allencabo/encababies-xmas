create or replace function public.remove_item(p_id uuid, p_who text, p_pw text) returns boolean
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not check_adult(p_who,p_pw) then raise exception 'not allowed'; end if;
  delete from items where id = p_id and (
    (claimed_by is not null and claimed_by = p_who)
    or (claimed_by is null and (added_by = p_who or p_who = 'Allen'))
  );
  return found;
end $$;
