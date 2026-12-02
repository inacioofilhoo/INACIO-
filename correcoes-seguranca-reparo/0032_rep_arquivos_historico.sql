-- =====================================================================================================
-- Central de Reparos Externos · 0032 · histórico dos arquivos de escopo (rep_arquivos)
-- Revisão de 02/12/2026. Só ESTRUTURA: não altera nem apaga nenhum dado existente.
--
-- Os 217 arquivos de escopo ficam em rep_arquivos (base64), sem histórico: quem tem acesso ao módulo
-- pode substituir ou apagar um arquivo e não há como voltar. Agora, antes de cada substituição ou
-- exclusão, a versão anterior é copiada para rep_arquivos_historico e guardada por 180 dias.
-- Restaurar: ver o roteiro em BACKUP.md (insert ... select a partir do histórico).
-- =====================================================================================================

do $$
begin
  if to_regclass('public.rep_arquivos') is null then
    raise exception 'Falta rep_arquivos. Nada foi aplicado.';
  end if;
end $$;

create table if not exists public.rep_arquivos_historico (
  hist_id        bigserial primary key,
  id             text not null,
  nome           text,
  mime           text,
  b64            text not null,
  atualizado_em  timestamptz,
  atualizado_por uuid,
  operacao       text not null check (operacao in ('SUBSTITUIDO', 'APAGADO')),
  guardado_em    timestamptz not null default now(),
  guardado_por   uuid
);
create index if not exists rep_arquivos_historico_id on public.rep_arquivos_historico (id, guardado_em desc);
create index if not exists rep_arquivos_historico_guardado on public.rep_arquivos_historico (guardado_em);

alter table public.rep_arquivos_historico enable row level security;
revoke all on public.rep_arquivos_historico from public, anon, authenticated;
grant select on public.rep_arquivos_historico to authenticated;
grant all on public.rep_arquivos_historico to service_role;
drop policy if exists "rep_arquivos_historico: leitura" on public.rep_arquivos_historico;
create policy "rep_arquivos_historico: leitura" on public.rep_arquivos_historico
  for select to authenticated using (public.reparo_tem_acesso());

create or replace function public.rep_arquivos_guardar_versao()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, pg_temp
as $function$
begin
  -- Gravação que não muda o arquivo (mesmo conteúdo, nome e tipo) não gera cópia.
  if tg_op = 'UPDATE'
     and new.b64 is not distinct from old.b64
     and new.nome is not distinct from old.nome
     and new.mime is not distinct from old.mime then
    return new;
  end if;

  insert into public.rep_arquivos_historico (id, nome, mime, b64, atualizado_em, atualizado_por, operacao, guardado_por)
  values (old.id, old.nome, old.mime, old.b64, old.atualizado_em, old.atualizado_por,
          case when tg_op = 'DELETE' then 'APAGADO' else 'SUBSTITUIDO' end, auth.uid());

  delete from public.rep_arquivos_historico where guardado_em < now() - interval '180 days';

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end
$function$;

revoke all on function public.rep_arquivos_guardar_versao() from public, anon, authenticated;

drop trigger if exists rep_arquivos_guardar_versao on public.rep_arquivos;
create trigger rep_arquivos_guardar_versao
before update or delete on public.rep_arquivos
for each row execute function public.rep_arquivos_guardar_versao();
