-- 041 — Lembretes (040) saem por uma fila lida pelo VPS, não mais do Postgres
--
-- Problema (achado em 04/12/2026, confirmado em 07/12): o banco do Supabase
-- NÃO alcança o VPS da Evolution (72.61.48.156) — toda chamada do pg_net
-- esgota o tempo de conexão e nenhum pedido chega ao VPS. Como o 040 gravava
-- 'sent' sem olhar a resposta, os 11 lembretes de 04 a 07/12 ficaram como
-- enviados sem ter saído. O site (Hostinger) e os serviços do VPS chegam à
-- Evolution normalmente.
--
-- Agora (decisão do Gelson, 07/12/2026 — "Confirmo fila"):
--   * O banco continua decidindo quem lembrar e quando (040), mas só grava a
--     mensagem em public.whatsapp_outbox.
--   * Um serviço no VPS (/root/vpreq-lembretes, systemd) pega a fila a cada
--     minuto (outbox_claim), envia pela Evolution local e devolve o resultado
--     (outbox_result), que grava whatsapp_notification_log com o status REAL
--     (sent + http_status, ou error + error_detail).
--   * Mensagem que espera mais de 2h na fila (serviço parado) não sai mais:
--     vira 'expirado' — lembrete velho não serve e o link rápido é de 24h.
--   * Até 3 tentativas por mensagem; depois 'erro'.
--
-- O aviso de SLA ao requisitante (035) passa pela mesma fila (Gelson, 07/12/2026:
-- "Confirmo religar com 035"); a chave da Evolution que estava embutida na
-- função sai do banco. Como agora a mensagem chega de verdade, o 035 passa a
-- respeitar o horário comercial (seg–sex 8h–18h): o cron de 4 em 4h também
-- roda às 21h, 1h e 5h de Brasília e mandaria WhatsApp de madrugada.
-- O segredo 'evolution_apikey' do Vault deixa de ser usado.

create table if not exists public.whatsapp_outbox (
  id               bigserial primary key,
  created_at       timestamptz not null default now(),
  stage            text not null,
  requisition_id   uuid references public.requisitions(id) on delete set null,
  ticket_number    text,
  recipient_number text not null,
  text             text not null,
  status           text not null default 'pendente'
                   check (status in ('pendente', 'enviando', 'enviado', 'erro', 'expirado')),
  attempts         int not null default 0,
  locked_at        timestamptz,
  finished_at      timestamptz,
  http_status      int,
  error_detail     text
);

create index if not exists whatsapp_outbox_abertos
  on public.whatsapp_outbox (id) where status in ('pendente', 'enviando');

alter table public.whatsapp_outbox enable row level security;

drop policy if exists whatsapp_outbox_select_admin on public.whatsapp_outbox;
create policy whatsapp_outbox_select_admin
on public.whatsapp_outbox
for select
to authenticated
using (private.has_role('admin'));

-- Texto pode ter link de aprovação rápida: ninguém lê pela API além do admin
-- (política acima) e só o service_role (serviço do VPS) mexe, via funções.
revoke all on public.whatsapp_outbox from anon, authenticated;
grant select on public.whatsapp_outbox to authenticated;
revoke all on sequence public.whatsapp_outbox_id_seq from anon, authenticated;

-- ─── Lado do serviço do VPS ──────────────────────────────────────────────────

-- Expira o que passou de 2h e entrega até p_limit mensagens para envio.
-- 'enviando' parado há mais de 10 min (serviço caiu no meio) volta a ser pego.
create or replace function public.outbox_claim(p_limit int default 10)
returns setof public.whatsapp_outbox
language plpgsql
security definer
set search_path = public
as $$
begin
  with exp as (
    update public.whatsapp_outbox
       set status = 'expirado', finished_at = now(),
           error_detail = coalesce(error_detail, 'mais de 2h na fila sem envio')
     where status in ('pendente', 'enviando')
       and created_at <= now() - interval '2 hours'
     returning *
  )
  insert into public.whatsapp_notification_log
    (stage, requisition_id, ticket_number, recipient_number, status, http_status, error_detail)
  select stage, requisition_id, ticket_number, recipient_number, 'error', http_status,
         'expirado: ' || coalesce(error_detail, '')
    from exp;

  return query
  with pegos as (
    update public.whatsapp_outbox o
       set status = 'enviando', locked_at = now(), attempts = o.attempts + 1
     where o.id in (
       select id from public.whatsapp_outbox
        where status = 'pendente'
           or (status = 'enviando' and locked_at < now() - interval '10 minutes')
        order by id
        limit greatest(1, least(coalesce(p_limit, 10), 50))
        for update skip locked)
    returning o.*)
  select * from pegos order by id;
end;
$$;

-- Resultado do envio. Sucesso ou 3ª falha fecham a mensagem e gravam o log.
create or replace function public.outbox_result(p_id bigint, p_ok boolean, p_http int, p_error text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  o public.whatsapp_outbox%rowtype;
begin
  select * into o from public.whatsapp_outbox where id = p_id and status = 'enviando' for update;
  if not found then
    return;
  end if;

  if p_ok then
    update public.whatsapp_outbox
       set status = 'enviado', finished_at = now(), http_status = p_http, error_detail = null
     where id = p_id;
    insert into public.whatsapp_notification_log
      (stage, requisition_id, ticket_number, recipient_number, status, http_status)
    values (o.stage, o.requisition_id, o.ticket_number, o.recipient_number, 'sent', p_http);
  elsif o.attempts >= 3 then
    update public.whatsapp_outbox
       set status = 'erro', finished_at = now(), http_status = p_http, error_detail = left(p_error, 500)
     where id = p_id;
    insert into public.whatsapp_notification_log
      (stage, requisition_id, ticket_number, recipient_number, status, http_status, error_detail)
    values (o.stage, o.requisition_id, o.ticket_number, o.recipient_number, 'error', p_http, left(p_error, 500));
  else
    update public.whatsapp_outbox
       set status = 'pendente', http_status = p_http, error_detail = left(p_error, 500)
     where id = p_id;
  end if;
end;
$$;

revoke all on function public.outbox_claim(int) from public, anon, authenticated;
revoke all on function public.outbox_result(bigint, boolean, int, text) from public, anon, authenticated;
grant execute on function public.outbox_claim(int) to service_role;
grant execute on function public.outbox_result(bigint, boolean, int, text) to service_role;

-- ─── 040 passa a gravar na fila ──────────────────────────────────────────────

drop function if exists private.pending_reminders_send(text, uuid, text, text, text, text);

create or replace function private.pending_reminders_send(
  p_stage text, p_requisition_id uuid, p_ticket text, p_number text, p_text text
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
  else
    insert into public.whatsapp_outbox (stage, requisition_id, ticket_number, recipient_number, text)
    values (p_stage, p_requisition_id, p_ticket, digits, p_text);
  end if;
end;
$$;

revoke all on function private.pending_reminders_send(text, uuid, text, text, text) from public;

create or replace function private.pending_reminders_check()
returns void
language plpgsql
security definer
set search_path = public, private, extensions
as $$
declare
  local_now timestamp := now() at time zone 'America/Sao_Paulo';
  base_url text := 'https://vprequisicoes.vpsistema.com';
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
                                               dest.whatsapp_number, msg);
      end loop;
      if v_found = 0 then
        perform private.pending_reminders_send('LEMBRETE_CIENCIA', rec.requisition_id, rec.ticket_number, '', msg);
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
          if coalesce(dest.whatsapp_number, '') <> '' then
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
                                                 dest.whatsapp_number, msg);
        end loop;
      end if;
      if v_found = 0 then
        perform private.pending_reminders_send('LEMBRETE_APROVACAO', rec.requisition_id, rec.ticket_number, '', '');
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

-- ─── 035 (SLA) passa a gravar na fila ────────────────────────────────────────

create or replace function private.sla_check_and_notify()
returns void
language plpgsql
security definer
set search_path = public, private
as $$
declare
  local_now timestamp := now() at time zone 'America/Sao_Paulo';
  rec record;
  base_url text := 'https://vprequisicoes.vpsistema.com';
  digits text;
  msg text;
begin
  -- Horário comercial: seg (1) a sex (5), 8h às 17h59 de Brasília. Fora dele o
  -- aviso fica para a próxima rodada útil (sla_notifications não é tocado).
  if extract(isodow from local_now) > 5
     or extract(hour from local_now) < 8
     or extract(hour from local_now) >= 18 then
    return;
  end if;

  for rec in select * from private.sla_active_breaches() loop
    digits := regexp_replace(coalesce(rec.whatsapp_number, ''), '\D', '', 'g');

    msg := format(
      E'⏰ Sua requisição *%s* está vencida na etapa atual (%s).\n\n%s\n\nJá são %s horas nessa etapa (meta: %sh) — vale a pena acompanhar.\n\n🔗 Acompanhar: %s/',
      rec.ticket_number, rec.stage, rec.title, rec.hours_elapsed, rec.target_hours, base_url
    );

    if digits = '' then
      insert into public.whatsapp_notification_log (stage, requisition_id, ticket_number, recipient_number, status)
      values ('REQUISITANTE_SLA_VENCIDO', rec.requisition_id, rec.ticket_number, '', 'skipped_no_number');
    else
      insert into public.whatsapp_outbox (stage, requisition_id, ticket_number, recipient_number, text)
      values ('REQUISITANTE_SLA_VENCIDO', rec.requisition_id, rec.ticket_number, digits, msg);
    end if;

    insert into public.sla_notifications (requisition_id, stage, last_notified_at)
    values (rec.requisition_id, rec.stage, now())
    on conflict (requisition_id, stage) do update set last_notified_at = excluded.last_notified_at;
  end loop;
end;
$$;

revoke all on function private.sla_check_and_notify() from public;
grant execute on function private.sla_check_and_notify() to postgres;

-- ─── Acerto do que não saiu (04–07/12/2026) ─────────────────────────────────
-- Nenhum lembrete chegou: o log passa a dizer isso e a contagem recomeça,
-- para ninguém perder os 3 lembretes a que tem direito.

update public.whatsapp_notification_log
   set status = 'error',
       error_detail = 'não entregue: o banco não alcança a Evolution (rede); a contagem recomeçou com a fila do VPS (041)'
 where stage in ('LEMBRETE_CIENCIA', 'LEMBRETE_APROVACAO')
   and status = 'sent'
   and http_status is null;   -- só os do caminho antigo; os da fila têm http_status

delete from public.pending_reminders;   -- toda contagem até aqui é do caminho antigo
