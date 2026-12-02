alter table public.sweetie_equipment
  add column service_tags text[] not null default '{}',
  add column shipped_on date,
  add column remaining_years numeric(4,1) check (remaining_years >= 0),
  add column cosmetic_grade text check (cosmetic_grade in ('A','B','C')),
  add column erasure_certified boolean,
  add column erasure_method text check (char_length(erasure_method) <= 120),
  add column erasure_certificate text check (char_length(erasure_certificate) <= 250);
grant update(service_tags,shipped_on,remaining_years,cosmetic_grade,erasure_certified,erasure_method,erasure_certificate)
  on public.sweetie_equipment to authenticated;

update public.sweetie_equipment set price=case
  when tier='standard' and ram=8 and ssd=256 then 5959
  when tier='standard' and ram=16 and ssd=512 then 7059
  when tier='standard' and ram=16 and ssd=1024 then 8159
  when tier='advanced' and ram=16 and ssd=512 then 10059
  when tier='advanced' and ram=32 and ssd=512 then 11059
  when tier='advanced' and ram=32 and ssd=1024 then 12159
  else price end where product='refurb';
update public.sweetie_accessories set price=case accessory
  when 'monitor' then 1654 when 'headset' then 723 when 'keyboard' then 215 when 'mouse' then 125 end;

alter table public.sweetie_quotes add column proposal_seconds integer check (proposal_seconds between 0 and 86400);
create table public.sweetie_pilot (
  quote_id uuid primary key references public.sweetie_quotes(id) on delete cascade,
  company text not null,
  quote_total integer not null,
  comision_esperada numeric(12,2) generated always as (quote_total * 0.30) stored,
  proposal_seconds integer,
  quoted_at timestamptz not null,
  partner text check (char_length(partner)<=140),
  status text not null default 'borrador' check (status in ('borrador','enviada','cotizada','cerrada','perdida')),
  sent_on date,
  check(status='borrador' or nullif(btrim(partner),'') is not null and sent_on is not null)
);
alter table public.sweetie_pilot enable row level security;
revoke all on public.sweetie_pilot from public, anon, authenticated;
grant select on public.sweetie_pilot to authenticated;
grant update(partner,status,sent_on) on public.sweetie_pilot to authenticated;
create policy pilot_read on public.sweetie_pilot for select to authenticated using ((select sweetie_private.is_admin()));
create policy pilot_update on public.sweetie_pilot for update to authenticated
  using ((select sweetie_private.is_admin())) with check ((select sweetie_private.is_admin()));
create function sweetie_private.track_pilot_quote() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.proposal_seconds is not null then
    insert into public.sweetie_pilot(quote_id,company,quote_total,proposal_seconds,quoted_at)
    values(new.id,new.company,new.total,new.proposal_seconds,new.created_at);
  end if;
  return new;
end;
$$;
revoke all on function sweetie_private.track_pilot_quote() from public, anon, authenticated;
create trigger sweetie_quote_to_pilot after insert on public.sweetie_quotes
  for each row execute function sweetie_private.track_pilot_quote();
