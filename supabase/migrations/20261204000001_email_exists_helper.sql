-- Secure helper strictly for service_role to check whether an email is registered
-- before initiating the 6-digit OTP password reset flow.
create or replace function public.is_email_registered(p_email text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_normalized text;
begin
  v_normalized := lower(trim(coalesce(p_email, '')));
  if v_normalized = '' or position('@' in v_normalized) = 0 then
    return false;
  end if;

  return exists (
    select 1
    from auth.users
    where lower(email) = v_normalized
      and deleted_at is null
  );
end;
$$;

revoke all on function public.is_email_registered(text) from public, anon, authenticated;
grant execute on function public.is_email_registered(text) to service_role;
