-- 042 — Lembretes e aviso de prazo vencido respeitam feriados
--
-- Pedido do Gelson (13/12/2026): "feriados é para corrigir — se já existe tabela no hub, faça respeitar".
-- Os lembretes de ciência/aprovação (040/041) e o aviso de prazo vencido ao requisitante (035/041) saíam em
-- feriado de dia útil. Agora não saem em feriado; o que vencer no feriado sai às 8h do próximo dia útil.
--
-- Fonte dos feriados: a tabela calendario_feriados do VP HUB (a mesma que o gi-avisos usa: ativo e
-- bloqueia_envio). Este banco não alcança o do HUB, então:
--   * public.feriados guarda a cópia (semeada abaixo com as 39 datas de hoje, 2026–2028);
--   * o serviço vpreq-lembretes, no VPS, lê o HUB a cada 6h e chama public.feriados_sincronizar.
--   Se a leitura falhar, a última cópia continua valendo.
--
-- Só o calendário de ENVIO muda: as metas de prazo (horas) continuam contando como antes.

create table if not exists public.feriados (
  data          date primary key,
  descricao     text not null default '',
  atualizado_em timestamptz not null default now()
);

alter table public.feriados enable row level security;
revoke all on public.feriados from anon, authenticated;

drop policy if exists feriados_select_admin on public.feriados;
create policy feriados_select_admin on public.feriados for select to authenticated using (private.has_role('admin'));
grant select on public.feriados to authenticated;

insert into public.feriados (data, descricao) values
  ('2026-01-01', 'Confraternização Universal'),
  ('2026-04-03', 'Sexta-feira Santa'),
  ('2026-04-21', 'Tiradentes'),
  ('2026-05-01', 'Dia do Trabalho'),
  ('2026-06-04', 'Corpus Christi'),
  ('2026-07-09', 'Revolução Constitucionalista (SP)'),
  ('2026-09-07', 'Independência do Brasil'),
  ('2026-10-12', 'Nossa Senhora Aparecida'),
  ('2026-11-02', 'Finados'),
  ('2026-11-15', 'Proclamação da República'),
  ('2026-11-20', 'Consciência Negra'),
  ('2026-12-08', 'Aniversário de Guarulhos (N. Sra. da Conceição)'),
  ('2026-12-25', 'Natal'),
  ('2027-01-01', 'Confraternização Universal'),
  ('2027-03-26', 'Sexta-feira Santa'),
  ('2027-04-21', 'Tiradentes'),
  ('2027-05-01', 'Dia do Trabalho'),
  ('2027-05-27', 'Corpus Christi'),
  ('2027-07-09', 'Revolução Constitucionalista (SP)'),
  ('2027-09-07', 'Independência do Brasil'),
  ('2027-10-12', 'Nossa Senhora Aparecida'),
  ('2027-11-02', 'Finados'),
  ('2027-11-15', 'Proclamação da República'),
  ('2027-11-20', 'Consciência Negra'),
  ('2027-12-08', 'Aniversário de Guarulhos (N. Sra. da Conceição)'),
  ('2027-12-25', 'Natal'),
  ('2028-01-01', 'Confraternização Universal'),
  ('2028-04-14', 'Sexta-feira Santa'),
  ('2028-04-21', 'Tiradentes'),
  ('2028-05-01', 'Dia do Trabalho'),
  ('2028-06-15', 'Corpus Christi'),
  ('2028-07-09', 'Revolução Constitucionalista (SP)'),
  ('2028-09-07', 'Independência do Brasil'),
  ('2028-10-12', 'Nossa Senhora Aparecida'),
  ('2028-11-02', 'Finados'),
  ('2028-11-15', 'Proclamação da República'),
  ('2028-11-20', 'Consciência Negra'),
  ('2028-12-08', 'Aniversário de Guarulhos (N. Sra. da Conceição)'),
  ('2028-12-25', 'Natal')
on conflict (data) do update set descricao = excluded.descricao;

-- Troca a cópia inteira pela lista do HUB. Lista vazia ou com data inválida não apaga nada.
create or replace function public.feriados_sincronizar(p_feriados jsonb)
returns int
language plpgsql
security definer
set search_path = public
as $$
declare
  n int;
begin
  if jsonb_typeof(p_feriados) <> 'array' or jsonb_array_length(p_feriados) = 0 then
    raise exception 'lista de feriados vazia ou inválida';
  end if;
  if exists (select 1 from jsonb_array_elements(p_feriados) e
              where coalesce(e->>'data', '') !~ '^\d{4}-\d{2}-\d{2}$') then
    raise exception 'data inválida na lista de feriados';
  end if;
  delete from public.feriados f
   where not exists (select 1 from jsonb_array_elements(p_feriados) e where (e->>'data')::date = f.data);
  insert into public.feriados (data, descricao, atualizado_em)
  select (e->>'data')::date, coalesce(e->>'descricao', ''), now() from jsonb_array_elements(p_feriados) e
  on conflict (data) do update set descricao = excluded.descricao, atualizado_em = now();
  select count(*) into n from public.feriados;
  return n;
end;
$$;

revoke all on function public.feriados_sincronizar(jsonb) from public, anon, authenticated;
grant execute on function public.feriados_sincronizar(jsonb) to service_role;

-- ─── Lembretes de ciência/aprovação: não saem em feriado ────────────────────

CREATE OR REPLACE FUNCTION private.pending_reminders_check()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'extensions'
AS $function$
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
     or extract(hour from local_now) >= 18
     or exists (select 1 from public.feriados f where f.data = local_now::date) then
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
$function$;

-- ─── Aviso de prazo vencido ao requisitante: não sai em feriado ─────────────

CREATE OR REPLACE FUNCTION private.sla_check_and_notify()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private'
AS $function$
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
     or extract(hour from local_now) >= 18
     or exists (select 1 from public.feriados f where f.data = local_now::date) then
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
$function$;
