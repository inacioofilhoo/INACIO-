-- Réplica mínima do ambiente Supabase para testar a 0031
create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
create schema auth;
create table auth.users (id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
grant usage on schema auth to anon, authenticated, service_role;
grant execute on function auth.uid() to anon, authenticated;
grant usage on schema public to anon, authenticated, service_role;

create table public.rep_admins (email text primary key);
create table public.rep_estado (id text primary key, dados jsonb not null, em text, atualizado_em timestamptz, atualizado_por uuid);
alter table public.rep_estado enable row level security;
create function public.reparo_tem_acesso() returns boolean language sql stable as $$ select auth.uid() is not null $$;
create policy "rep_estado: usuarios aprovados" on public.rep_estado for all to authenticated using (public.reparo_tem_acesso()) with check (public.reparo_tem_acesso());
grant select, insert, update, delete on public.rep_estado to authenticated;
grant all on public.rep_estado to service_role;

create table public.reparo_central_reparos (id int);
grant all on public.reparo_central_reparos to authenticated, anon;

-- gatilho de histórico existente (para garantir que convive)
create table public.rep_historico (id serial, dados jsonb);
create function public.rep_guardar_historico() returns trigger language plpgsql security definer set search_path = public as $$
begin insert into public.rep_historico(dados) values (old.dados); return new; end $$;
create trigger rep_estado_historico before update on public.rep_estado for each row execute function public.rep_guardar_historico();

-- função de servidor simulada (padrão 0029: liga o sinalizador antes do UPDATE)
create function public.rep_retornar_simulado(p_rep text) returns void language plpgsql security definer set search_path = public as $$
begin
  perform set_config('rep.servidor','1',true);
  update rep_estado set dados = jsonb_set(dados, '{reps}', (select jsonb_agg(case when e->>'id' = p_rep then e || '{"orcStatus":"","orcValor":"","orcNum":""}'::jsonb else e end) from jsonb_array_elements(dados->'reps') e)) where id = 'pecem';
end $$;
grant execute on function public.rep_retornar_simulado(text) to authenticated;
