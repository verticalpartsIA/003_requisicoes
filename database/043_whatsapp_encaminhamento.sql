-- 043 — Encaminhamento de avisos de WhatsApp (Gelson, 13/12/2026)
--
-- Alguns perfis não têm WhatsApp próprio, mas os avisos deles precisam chegar a
-- alguém:
--   * "Almoxarifado" é uma conta da equipe → avisos vão para Franklin e Tiago Acácio;
--   * Talita Silva usa o aparelho da Andreia → avisos vão para o número da Andreia.
--
-- Regra: os destinos de um perfil = o número dele (se tiver) + os números dos
-- encaminhamentos ativos, sem repetir número. Assim a Talita como compradora
-- (junto com a Andreia) gera UMA mensagem no aparelho, não duas.
--
-- O destino pode ser um perfil do VPRequisições (o número é lido na hora, do
-- perfil) ou um número fixo, para quem ainda não tem conta aqui (Tiago Acácio;
-- número conferido no vpsistema, fonte oficial, em 13/12/2026).

create table if not exists public.whatsapp_encaminhamento (
  id                 uuid primary key default gen_random_uuid(),
  origem_profile_id  uuid not null references public.profiles(id) on delete cascade,
  destino_profile_id uuid references public.profiles(id) on delete cascade,
  destino_nome       text,
  destino_whatsapp   text,
  ativo              boolean not null default true,
  observacao         text,
  created_at         timestamptz not null default now(),
  constraint whatsapp_encaminhamento_destino_ck
    check (destino_profile_id is not null or coalesce(btrim(destino_whatsapp), '') <> '')
);

create unique index if not exists whatsapp_encaminhamento_unico
  on public.whatsapp_encaminhamento (origem_profile_id,
     coalesce(destino_profile_id::text, regexp_replace(destino_whatsapp, '\D', '', 'g')));

alter table public.whatsapp_encaminhamento enable row level security;

drop policy if exists whatsapp_encaminhamento_select_admin on public.whatsapp_encaminhamento;
create policy whatsapp_encaminhamento_select_admin
  on public.whatsapp_encaminhamento for select to authenticated
  using (exists (select 1 from public.user_roles ur
                  where ur.user_id = auth.uid() and ur.role = 'admin'));

-- Números (só dígitos, sem repetição) que devem receber os avisos destes perfis.
create or replace function public.whatsapp_destinos(p_ids uuid[])
returns table (numero text)
language sql
stable
security definer
set search_path = public
as $$
  select distinct d.numero
    from (
      select regexp_replace(coalesce(p.whatsapp_number, ''), '\D', '', 'g') as numero
        from public.profiles p
       where p.id = any(p_ids)
      union all
      select regexp_replace(coalesce(nullif(btrim(dp.whatsapp_number), ''), e.destino_whatsapp, ''), '\D', '', 'g')
        from public.whatsapp_encaminhamento e
        left join public.profiles dp on dp.id = e.destino_profile_id
       where e.ativo and e.origem_profile_id = any(p_ids)
    ) d
   where d.numero <> '';
$$;

revoke all on function public.whatsapp_destinos(uuid[]) from public, anon, authenticated;
grant execute on function public.whatsapp_destinos(uuid[]) to service_role, postgres;

-- Aviso de prazo vencido ao requisitante (035/041/042) passa a usar os destinos.
-- Igual à versão do 042, só troca "um número" por "os números do requisitante".
create or replace function private.sla_check_and_notify()
returns void
language plpgsql
security definer
set search_path = public, private
as $function$
declare
  local_now timestamp := now() at time zone 'America/Sao_Paulo';
  rec record;
  base_url text := 'https://vprequisicoes.vpsistema.com';
  v_profile uuid;
  v_num text;
  v_found int;
  msg text;
begin
  -- Horário comercial: seg (1) a sex (5), 8h às 17h59 de Brasília. Fora dele o
  -- aviso fica para a próxima rodada útil (sla_notifications não é tocado).
  if extract(isodow from local_now) > 5
     or extract(hour from local_now) < 8
     or extract(hour from local_now) >= 18
     or exists (select 1 from public.feriados f where f.data = local_now::date) then
    return;
  end if;

  for rec in select * from private.sla_active_breaches() loop
    msg := format(
      E'⏰ Sua requisição *%s* está vencida na etapa atual (%s).\n\n%s\n\nJá são %s horas nessa etapa (meta: %sh) — vale a pena acompanhar.\n\n🔗 Acompanhar: %s/',
      rec.ticket_number, rec.stage, rec.title, rec.hours_elapsed, rec.target_hours, base_url
    );

    select r.requester_profile_id into v_profile
      from public.requisitions r where r.id = rec.requisition_id;

    v_found := 0;
    for v_num in
      select w.numero from public.whatsapp_destinos(array[v_profile]) w where v_profile is not null
      union
      select regexp_replace(coalesce(rec.whatsapp_number, ''), '\D', '', 'g')
       where v_profile is null and coalesce(rec.whatsapp_number, '') <> ''
    loop
      v_found := v_found + 1;
      insert into public.whatsapp_outbox (stage, requisition_id, ticket_number, recipient_number, text)
      values ('REQUISITANTE_SLA_VENCIDO', rec.requisition_id, rec.ticket_number, v_num, msg);
    end loop;

    if v_found = 0 then
      insert into public.whatsapp_notification_log (stage, requisition_id, ticket_number, recipient_number, status)
      values ('REQUISITANTE_SLA_VENCIDO', rec.requisition_id, rec.ticket_number, '', 'skipped_no_number');
    end if;

    insert into public.sla_notifications (requisition_id, stage, last_notified_at)
    values (rec.requisition_id, rec.stage, now())
    on conflict (requisition_id, stage) do update set last_notified_at = excluded.last_notified_at;
  end loop;
end;
$function$;

revoke all on function private.sla_check_and_notify() from public;
grant execute on function private.sla_check_and_notify() to postgres;

-- Regras pedidas pelo Gelson em 13/12/2026.
insert into public.whatsapp_encaminhamento (origem_profile_id, destino_profile_id, destino_nome, observacao)
select o.id, d.id, d.full_name, 'Almoxarifado (conta da equipe) → Franklin'
  from public.profiles o, public.profiles d
 where o.email = 'almoxarifado@verticalparts.com.br' and d.email = 'franklin.costa@verticalparts.com.br'
on conflict do nothing;

-- Almoxarifado → Tiago Acácio: ele não tem conta no VPRequisições, então o
-- destino é o número dele no vpsistema. O repositório é público: o número NÃO
-- fica aqui; foi inserido direto no banco na aplicação (13/12/2026).

insert into public.whatsapp_encaminhamento (origem_profile_id, destino_profile_id, destino_nome, observacao)
select o.id, d.id, d.full_name, 'Talita usa o aparelho da Andreia'
  from public.profiles o, public.profiles d
 where o.email = 'talita.silva@verticalparts.com.br' and d.email = 'andreia.oliveira@verticalparts.com.br'
on conflict do nothing;
