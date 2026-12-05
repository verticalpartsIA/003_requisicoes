-- 040 — Lembrete por WhatsApp de ciência e aprovação paradas há 4h
--
-- Pedido do Gelson (04/12/2026): o aviso de "tem ciência/aprovação pra você"
-- chega, o gestor ou o aprovador lê, deixa pra depois e esquece. Medido nos
-- últimos 30 dias: 22 de 63 ciências e 27 de 44 aprovações demoraram mais de
-- 4h. O aviso de SLA (035) só fala com o REQUISITANTE e só depois de 24h/72h;
-- este lembrete fala com QUEM PRECISA DECIDIR.
--
-- Regras (decididas pelo Gelson em 04/12/2026):
--   * Etapas: GESTOR (ciência) e APROVAÇÃO (alçada financeira).
--   * 1º lembrete quando a requisição completa 4h parada na etapa; depois a
--     cada 4h, no máximo 3 lembretes por etapa. Se a requisição sair e voltar
--     para a etapa (ex.: preço corrigido volta pra aprovação), conta de novo.
--   * Só em horário comercial: seg a sex, 8h às 18h (Brasília). Prazo que
--     vence à noite ou no fim de semana sai às 8h do próximo dia útil.
--     Feriado não é tratado (o sistema não tem tabela de feriados).
--   * Pendências com mais de 7 dias na etapa ficam de fora (havia 13 paradas
--     em Aprovação há mais de 1 mês em 04/12 — tratadas à parte).
--
-- Destinatários — mesma regra das telas e do aviso original:
--   * GESTOR: requisitions.approver_id (aprovador designado, carimbado na
--     criação) ou, sem ele, os department_managers do requester_department
--     (features/gestor/api.ts::listGestorQueue).
--   * APROVAÇÃO: user_roles role='aprovador' com approval_tier igual ao
--     approval_level da aprovação pendente (APROVACAO_PENDENTE em
--     features/whatsapp/server.ts). Cada aprovador recebe um link NOVO de
--     aprovação rápida (24h, uso único, só o hash no banco — mesma forma de
--     features/approvals/quick-link.server.ts).
--
-- Início da etapa: último audit_logs com new_status da etapa (cobre volta
-- para a etapa), senão requisitions.created_at.
--
-- Envio: Evolution direto do Postgres (pg_net), como o 035. A chave vem do
-- Vault (segredo 'evolution_apikey'); sem o segredo nada é enviado e a
-- tentativa fica no log como skipped_no_apikey. Configuração, uma vez, no SQL
-- editor (o valor NUNCA entra neste arquivo nem no git):
--   select vault.create_secret('<EVOLUTION_APIKEY>', 'evolution_apikey');
--
-- Log: whatsapp_notification_log com stage LEMBRETE_CIENCIA /
-- LEMBRETE_APROVACAO.

create table if not exists public.pending_reminders (
  requisition_id uuid not null references public.requisitions(id) on delete cascade,
  stage          text not null check (stage in ('GESTOR', 'APROVAÇÃO')),
  stage_start    timestamptz not null,
  sent_count     int not null default 0,
  last_sent_at   timestamptz,
  primary key (requisition_id, stage)
);

alter table public.pending_reminders enable row level security;

drop policy if exists pending_reminders_select_admin on public.pending_reminders;
create policy pending_reminders_select_admin
on public.pending_reminders
for select
to authenticated
using (private.has_role('admin'));

-- Só a função SECURITY DEFINER abaixo escreve.
grant select on public.pending_reminders to authenticated;

-- ─── Pendências elegíveis agora ──────────────────────────────────────────────

create or replace function private.pending_reminders_due()
returns table (
  requisition_id  uuid,
  ticket_number   text,
  title           text,
  requester_name  text,
  stage           text,
  stage_start     timestamptz,
  hours_elapsed   numeric,
  next_count      int
)
language sql
stable
security definer
set search_path = public, private
as $$
  with pend as (
    select
      r.id,
      r.ticket_number,
      r.title,
      r.requester_name,
      r.status::text as stage,
      coalesce(
        (select max(a.created_at) from public.audit_logs a
          where a.requisition_id = r.id and a.new_status = r.status),
        r.created_at
      ) as stage_start
    from public.requisitions r
    where r.status in ('GESTOR', 'APROVAÇÃO')
  )
  select
    p.id,
    p.ticket_number,
    p.title,
    p.requester_name,
    p.stage,
    p.stage_start,
    round(extract(epoch from (now() - p.stage_start)) / 3600.0, 1),
    case when pr.stage_start = p.stage_start then pr.sent_count + 1 else 1 end
  from pend p
  left join public.pending_reminders pr
    on pr.requisition_id = p.id and pr.stage = p.stage
  where now() - p.stage_start >= interval '4 hours'
    and now() - p.stage_start <= interval '7 days'
    and (
      pr.requisition_id is null
      or pr.stage_start <> p.stage_start
      or (pr.sent_count < 3 and pr.last_sent_at <= now() - interval '4 hours')
    );
$$;

revoke all on function private.pending_reminders_due() from public;
grant execute on function private.pending_reminders_due() to service_role;

-- ─── Envio ───────────────────────────────────────────────────────────────────

create or replace function private.pending_reminders_send(
  p_stage text, p_requisition_id uuid, p_ticket text, p_number text, p_text text, p_apikey text
)
returns void
language plpgsql
security definer
set search_path = public, private
as $$
declare
  digits text := regexp_replace(coalesce(p_number, ''), '\D', '', 'g');
begin
  if digits = '' then
    insert into public.whatsapp_notification_log (stage, requisition_id, ticket_number, recipient_number, status)
    values (p_stage, p_requisition_id, p_ticket, '', 'skipped_no_number');
  elsif coalesce(p_apikey, '') = '' then
    insert into public.whatsapp_notification_log (stage, requisition_id, ticket_number, recipient_number, status)
    values (p_stage, p_requisition_id, p_ticket, digits, 'skipped_no_apikey');
  else
    perform net.http_post(
      url := 'http://72.61.48.156:8080/message/sendText/pv360',
      headers := jsonb_build_object('Content-Type', 'application/json', 'apikey', p_apikey),
      body := jsonb_build_object('number', digits, 'text', p_text)
    );
    insert into public.whatsapp_notification_log (stage, requisition_id, ticket_number, recipient_number, status)
    values (p_stage, p_requisition_id, p_ticket, digits, 'sent');
  end if;
end;
$$;

revoke all on function private.pending_reminders_send(text, uuid, text, text, text, text) from public;

create or replace function private.pending_reminders_check()
returns void
language plpgsql
security definer
set search_path = public, private, extensions
as $$
declare
  local_now timestamp := now() at time zone 'America/Sao_Paulo';
  base_url text := 'https://vprequisicoes.vpsistema.com';
  apikey text;
  rec record;
  dest record;
  v_req public.requisitions%rowtype;
  v_approval public.approvals%rowtype;
  v_found int;
  token text;
  horas text;
  msg text;
begin
  -- Horário comercial: seg (1) a sex (5), 8h às 17h59 de Brasília.
  if extract(isodow from local_now) > 5
     or extract(hour from local_now) < 8
     or extract(hour from local_now) >= 18 then
    return;
  end if;

  select decrypted_secret into apikey
    from vault.decrypted_secrets where name = 'evolution_apikey' limit 1;

  for rec in select * from private.pending_reminders_due() loop
    select * into v_req from public.requisitions where id = rec.requisition_id;
    horas := case when rec.hours_elapsed >= 24
                  then floor(rec.hours_elapsed / 24)::int || ' dia(s)'
                  else floor(rec.hours_elapsed)::int || 'h' end;
    v_found := 0;

    if rec.stage = 'GESTOR' then
      msg := format(
        E'⏰ Lembrete %s/3: o pedido *%s* feito por *%s* está há %s aguardando sua ciência.\n\n%s\n\n🔗 Dar ciência: %s/approval?req=%s',
        rec.next_count, rec.ticket_number, coalesce(nullif(btrim(rec.requester_name), ''), 'não informado'),
        horas, rec.title, base_url, rec.requisition_id
      );
      for dest in
        select p.id, p.whatsapp_number
          from public.profiles p
         where (v_req.approver_id is not null and p.id = v_req.approver_id)
            or (v_req.approver_id is null and p.id in (
                  select dm.manager_user_id from public.department_managers dm
                   where dm.department = v_req.requester_department))
      loop
        v_found := v_found + 1;
        perform private.pending_reminders_send('LEMBRETE_CIENCIA', rec.requisition_id, rec.ticket_number,
                                               dest.whatsapp_number, msg, apikey);
      end loop;
      if v_found = 0 then
        perform private.pending_reminders_send('LEMBRETE_CIENCIA', rec.requisition_id, rec.ticket_number,
                                               '', msg, apikey);
      end if;

    else -- APROVAÇÃO
      select * into v_approval from public.approvals
       where requisition_id = rec.requisition_id and decision = 'pending'
       order by created_at desc limit 1;
      if found then
        for dest in
          select p.id, p.whatsapp_number
            from public.user_roles ur
            join public.profiles p on p.id = ur.user_id
           where ur.role = 'aprovador' and ur.approval_tier = v_approval.approval_level
        loop
          v_found := v_found + 1;
          msg := format(
            E'⏰ Lembrete %s/3: aprovação pendente do ticket *%s* (Nível %s) há %s.\n\n%s — solicitante: %s\n\n',
            rec.next_count, rec.ticket_number, v_approval.approval_level, horas, rec.title,
            coalesce(nullif(btrim(rec.requester_name), ''), 'não informado')
          );
          if coalesce(dest.whatsapp_number, '') <> '' and coalesce(apikey, '') <> '' then
            -- Link novo de 1 toque, exclusivo deste aprovador (24h, uso único).
            token := rtrim(translate(encode(gen_random_bytes(32), 'base64'), '+/', '-_'), '=');
            insert into public.approval_quick_links (token_hash, approval_id, approver_id, expires_at)
            values (encode(digest(token, 'sha256'), 'hex'), v_approval.id, dest.id, now() + interval '24 hours');
            msg := msg || format(
              E'👉 Aprovar/Reprovar direto pelo celular (vale 24h, uso único):\n%s/aprovar/%s\n\n',
              base_url, token);
          end if;
          msg := msg || format('💻 Abrir no sistema: %s/approval?req=%s', base_url, rec.requisition_id);
          perform private.pending_reminders_send('LEMBRETE_APROVACAO', rec.requisition_id, rec.ticket_number,
                                                 dest.whatsapp_number, msg, apikey);
        end loop;
      end if;
      if v_found = 0 then
        perform private.pending_reminders_send('LEMBRETE_APROVACAO', rec.requisition_id, rec.ticket_number,
                                               '', '', apikey);
      end if;
    end if;

    insert into public.pending_reminders (requisition_id, stage, stage_start, sent_count, last_sent_at)
    values (rec.requisition_id, rec.stage, rec.stage_start, rec.next_count, now())
    on conflict (requisition_id, stage) do update
      set stage_start = excluded.stage_start,
          sent_count = excluded.sent_count,
          last_sent_at = excluded.last_sent_at;
  end loop;
end;
$$;

revoke all on function private.pending_reminders_check() from public;
grant execute on function private.pending_reminders_check() to postgres;

-- ─── Agendamento — a cada 15 min (a função sai na hora fora do horário) ────

select cron.schedule(
  'lembrete-ciencia-aprovacao',
  '*/15 * * * *',
  $$ select private.pending_reminders_check(); $$
);
