-- =====================================================================================================
-- Central de Reparos Externos · 0031 · travas de segurança no banco
-- Revisão de 01/12/2026. Só ESTRUTURA e PERMISSÕES: não altera nem apaga nenhum dado.
-- Rodar inteira numa transação. Pode ser reaplicada sem efeito colateral.
--
-- 1. A regra "só administradores apagam 5 ou mais reparos de uma vez" existia só no navegador
--    (ReparosExternos.tsx). Qualquer usuário do módulo, inclusive engenharia, podia contorná-la gravando
--    direto no banco, ou apagar a linha inteira de rep_estado. Agora o banco recusa.
-- 2. Depois de APROVADO, número, valor, data, PDF e proposta do orçamento podiam ser trocados por uma
--    gravação comum. Agora ficam como estavam; campo vazio ainda pode ser preenchido. O caminho para
--    mudar um orçamento aprovado continua sendo "retornar orçamento" (função do servidor).
-- 3. Tabelas reparo_central_* (vazias, telas removidas em 16/11) deixam de aceitar gravação.
-- 4. Funções de gatilho deixam de ser executáveis por anon/authenticated (gatilhos continuam disparando).
-- 5. Funções usadas nas políticas do bucket de anexos deixam de ser executáveis por anon.
--
-- Administradores (rep_admins) e as funções do servidor (sinalizador rep.servidor, migração 0029)
-- continuam podendo tudo, como hoje.
-- =====================================================================================================

-- 0. Pré-requisitos ------------------------------------------------------------------------------------
do $$
begin
  if to_regclass('public.rep_estado') is null or to_regclass('public.rep_admins') is null then
    raise exception 'Faltam rep_estado ou rep_admins. Nada foi aplicado.';
  end if;
  if not exists (select 1 from pg_trigger where tgname = 'rep_estado_proteger_decisao' and not tgisinternal) then
    raise exception 'A trava 0029 (rep_estado_proteger_decisao) não está instalada. Aplique a 0029 antes. Nada foi aplicado.';
  end if;
end $$;

-- 1a. Ninguém apaga a linha inteira dos reparos pelo site --------------------------------------------
revoke delete on public.rep_estado from anon, authenticated;

-- 1b. Limite de exclusão em massa para quem não é administrador --------------------------------------
create or replace function public.rep_limitar_exclusao()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, pg_temp
as $function$
declare
  v_limite constant integer := 5;   -- mesmo limite da ponte (LIMITE_EXCLUSAO em ReparosExternos.tsx)
  v_novos jsonb;
  v_removidos integer;
begin
  if current_setting('rep.servidor', true) = '1' then
    return new;
  end if;
  if exists (
    select 1
      from auth.users u
      join public.rep_admins a on lower(a.email) = lower(u.email)
     where u.id = auth.uid()
  ) then
    return new;
  end if;
  if jsonb_typeof(old.dados -> 'reps') is distinct from 'array' then
    return new;
  end if;

  -- Sem lista de reparos na gravação nova = todos os reparos antigos seriam apagados.
  v_novos := case when jsonb_typeof(new.dados -> 'reps') = 'array' then new.dados -> 'reps' else '[]'::jsonb end;

  -- Conta pelo ID: reparo antigo real (não exemplo) que não aparece na gravação nova.
  select count(*) into v_removidos
    from jsonb_array_elements(old.dados -> 'reps') as o(elem)
   where jsonb_typeof(o.elem) = 'object'
     and coalesce(o.elem ->> 'id', '') <> ''
     and coalesce(o.elem ->> 'exemplo', '') not in ('true', 't', '1')
     and not exists (
       select 1 from jsonb_array_elements(v_novos) as n(elem)
        where jsonb_typeof(n.elem) = 'object' and n.elem ->> 'id' = o.elem ->> 'id');

  if v_removidos >= v_limite then
    raise exception 'Recusado: somente os administradores podem apagar % ou mais reparos de uma vez (esta gravação apagaria %).',
      v_limite, v_removidos
      using errcode = '42501';
  end if;
  return new;
end
$function$;

revoke all on function public.rep_limitar_exclusao() from public, anon, authenticated;

drop trigger if exists rep_estado_limitar_exclusao on public.rep_estado;
create trigger rep_estado_limitar_exclusao
before update on public.rep_estado
for each row execute function public.rep_limitar_exclusao();

-- 2. Orçamento aprovado não muda por gravação comum --------------------------------------------------
create or replace function public.rep_proteger_orcamento_aprovado()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, pg_temp
as $function$
declare
  v_campos constant text[] := array['orcNum', 'orcValor', 'orcData', 'orcPdf', 'orcPdfNome', 'orcPropostaId'];
  v_reparos jsonb := '[]'::jsonb;
  v_reparo jsonb;
  v_anterior jsonb;
  v_campo text;
  v_mudou boolean := false;
begin
  if current_setting('rep.servidor', true) = '1' then
    return new;
  end if;
  if exists (
    select 1
      from auth.users u
      join public.rep_admins a on lower(a.email) = lower(u.email)
     where u.id = auth.uid()
  ) then
    return new;
  end if;
  if jsonb_typeof(new.dados -> 'reps') is distinct from 'array'
     or jsonb_typeof(old.dados -> 'reps') is distinct from 'array' then
    return new;
  end if;

  for v_reparo in
    select t.elem from jsonb_array_elements(new.dados -> 'reps') with ordinality as t(elem, ord) order by t.ord
  loop
    if jsonb_typeof(v_reparo) = 'object' then
      v_anterior := null;
      -- Identifica pelo ID, nunca pela posição.
      select t.elem into v_anterior
        from jsonb_array_elements(old.dados -> 'reps') with ordinality as t(elem, ord)
       where t.elem ->> 'id' = v_reparo ->> 'id'
       order by t.ord
       limit 1;
      if v_anterior is not null and coalesce(v_anterior ->> 'orcStatus', '') = 'APROVADO' then
        foreach v_campo in array v_campos loop
          -- Campo vazio pode ser preenchido; valor já gravado não pode ser trocado nem apagado.
          if coalesce(btrim(v_anterior ->> v_campo), '') <> ''
             and (v_reparo -> v_campo) is distinct from (v_anterior -> v_campo) then
            v_reparo := jsonb_set(v_reparo, array[v_campo], v_anterior -> v_campo);
            v_mudou := true;
          end if;
        end loop;
      end if;
    end if;
    v_reparos := v_reparos || jsonb_build_array(v_reparo);
  end loop;

  if v_mudou then
    new.dados := jsonb_set(new.dados, array['reps'], v_reparos, false);
  end if;
  return new;
end
$function$;

revoke all on function public.rep_proteger_orcamento_aprovado() from public, anon, authenticated;

drop trigger if exists rep_estado_proteger_orcamento on public.rep_estado;
create trigger rep_estado_proteger_orcamento
before update on public.rep_estado
for each row execute function public.rep_proteger_orcamento_aprovado();

-- 3. Tabelas da Central antiga (vazias, sem tela) só leitura ------------------------------------------
do $$
declare v_tabela text;
begin
  foreach v_tabela in array array['reparo_central_reparos', 'reparo_central_itens', 'reparo_central_fornecedores',
                                  'reparo_central_gpg', 'reparo_central_fa_objects', 'reparo_central_parametros'] loop
    if to_regclass('public.' || v_tabela) is not null then
      execute format('revoke insert, update, delete, truncate on public.%I from anon, authenticated', v_tabela);
    end if;
  end loop;
end $$;

-- 4. Funções de gatilho do módulo: ninguém chama diretamente ------------------------------------------
do $$
declare v_funcao regprocedure;
begin
  for v_funcao in
    select p.oid::regprocedure
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.prorettype = 'trigger'::regtype
       and (p.proname like 'rep\_%' or p.proname like 'reparo\_%')
  loop
    execute format('revoke all on function %s from public, anon, authenticated', v_funcao);
  end loop;
end $$;

-- 5. Funções das políticas do bucket de anexos: só usuários logados ----------------------------------
do $$
begin
  if to_regprocedure('public.reparo_anexos_caminho_permitido(text,boolean)') is not null then
    revoke all on function public.reparo_anexos_caminho_permitido(text, boolean) from public, anon;
    grant execute on function public.reparo_anexos_caminho_permitido(text, boolean) to authenticated;
  end if;
  if to_regprocedure('public.reparo_anexos_pode_remover(uuid)') is not null then
    revoke all on function public.reparo_anexos_pode_remover(uuid) from public, anon;
    grant execute on function public.reparo_anexos_pode_remover(uuid) to authenticated;
  end if;
end $$;
