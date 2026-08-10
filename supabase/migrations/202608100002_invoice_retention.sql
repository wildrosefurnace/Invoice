alter table public.invoices
  add column if not exists archived_at timestamptz;

create index if not exists invoices_active_history_idx
  on public.invoices (user_id, created_at desc, invoice_number)
  where archived_at is null;

drop policy if exists "Owners can delete their invoices"
  on public.invoices;

create or replace function public.archive_invoice(target_invoice_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  owner_id uuid := auth.uid();
begin
  if owner_id is null then
    raise exception 'Authentication required';
  end if;

  update public.invoices
  set archived_at = now(),
      updated_at = now()
  where user_id = owner_id
    and id = target_invoice_id
    and archived_at is null;

  if not found then
    raise exception 'Invoice was not found';
  end if;
end;
$$;

revoke all on function public.archive_invoice(uuid) from public;
grant execute on function public.archive_invoice(uuid) to authenticated;
