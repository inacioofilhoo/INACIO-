\set ON_ERROR_STOP off
\pset pager off
create function pg_temp.como(p uuid) returns void language plpgsql as $$ begin perform set_config('request.jwt.claim.sub', p::text, true); end $$;
create function pg_temp.reps() returns text language sql as $$ select string_agg(e->>'id', ',' order by e->>'id') from rep_estado, jsonb_array_elements(dados->'reps') e where id='pecem' $$;
create function pg_temp.campo(r text, k text) returns text language sql as $$ select coalesce(e->>k, '<ausente>') from rep_estado, jsonb_array_elements(dados->'reps') e where id='pecem' and e->>'id' = r $$;
create function pg_temp.sem(ids text[]) returns jsonb language sql as $$ select jsonb_set(dados, '{reps}', (select coalesce(jsonb_agg(e), '[]') from jsonb_array_elements(dados->'reps') e where not (e->>'id' = any(ids)))) from rep_estado where id='pecem' $$;

\echo '--- T1 usuário apaga 4 reparos: deve PASSAR'
begin; select pg_temp.como('00000000-0000-0000-0000-0000000000bb'); set local role authenticated;
update rep_estado set dados = pg_temp.sem(array['r2','r3','r4','r5']) where id='pecem'; select pg_temp.reps(); rollback;

\echo '--- T2 usuário apaga 5 reparos: deve ser RECUSADO'
begin; select pg_temp.como('00000000-0000-0000-0000-0000000000bb'); set local role authenticated;
update rep_estado set dados = pg_temp.sem(array['r2','r3','r4','r5','r6']) where id='pecem'; rollback;

\echo '--- T3 usuário apaga 4 reais + 1 exemplo: deve PASSAR'
begin; select pg_temp.como('00000000-0000-0000-0000-0000000000bb'); set local role authenticated;
update rep_estado set dados = pg_temp.sem(array['r2','r3','r4','r5','r9']) where id='pecem'; select pg_temp.reps(); rollback;

\echo '--- T4 usuário grava dados sem lista de reparos: deve ser RECUSADO'
begin; select pg_temp.como('00000000-0000-0000-0000-0000000000bb'); set local role authenticated;
update rep_estado set dados = '{}'::jsonb where id='pecem'; rollback;

\echo '--- T5 usuário apaga a linha inteira: deve ser RECUSADO (sem permissão)'
begin; select pg_temp.como('00000000-0000-0000-0000-0000000000bb'); set local role authenticated;
delete from rep_estado where id='pecem'; rollback;

\echo '--- T6 administrador apaga 6 reparos: deve PASSAR'
begin; select pg_temp.como('00000000-0000-0000-0000-0000000000aa'); set local role authenticated;
update rep_estado set dados = pg_temp.sem(array['r2','r3','r4','r5','r6','r7']) where id='pecem'; select pg_temp.reps(); rollback;

\echo '--- T7 usuário troca valor do aprovado (deve voltar 1.000,00) e preenche PDF vazio (deve ficar x.pdf)'
begin; select pg_temp.como('00000000-0000-0000-0000-0000000000bb'); set local role authenticated;
update rep_estado set dados = jsonb_set(dados, '{reps}', (select jsonb_agg(case when e->>'id'='r1' then e || '{"orcValor":"50.000,00","orcPdf":"x.pdf","desc":"cilindro editado"}' else e end) from jsonb_array_elements(dados->'reps') e)) where id='pecem';
select pg_temp.campo('r1','orcValor') valor, pg_temp.campo('r1','orcPdf') pdf, pg_temp.campo('r1','desc') descricao; rollback;

\echo '--- T8 usuário remove o número do aprovado (deve voltar 100)'
begin; select pg_temp.como('00000000-0000-0000-0000-0000000000bb'); set local role authenticated;
update rep_estado set dados = jsonb_set(dados, '{reps}', (select jsonb_agg(case when e->>'id'='r1' then e - 'orcNum' else e end) from jsonb_array_elements(dados->'reps') e)) where id='pecem';
select pg_temp.campo('r1','orcNum') numero; rollback;

\echo '--- T9 usuário muda valor de reparo NÃO aprovado (deve ficar 2.500,00)'
begin; select pg_temp.como('00000000-0000-0000-0000-0000000000bb'); set local role authenticated;
update rep_estado set dados = jsonb_set(dados, '{reps}', (select jsonb_agg(case when e->>'id'='r2' then e || '{"orcValor":"2.500,00"}' else e end) from jsonb_array_elements(dados->'reps') e)) where id='pecem';
select pg_temp.campo('r2','orcValor') valor; rollback;

\echo '--- T10 função do servidor retorna o orçamento aprovado (status, valor e número devem ficar vazios)'
begin; select pg_temp.como('00000000-0000-0000-0000-0000000000bb'); set local role authenticated;
select public.rep_retornar_simulado('r1');
select pg_temp.campo('r1','orcStatus') status, pg_temp.campo('r1','orcValor') valor, pg_temp.campo('r1','orcNum') numero; rollback;

\echo '--- T11 usuário tenta aprovar direto (0029 deve manter vazio) e trocar status do aprovado'
begin; select pg_temp.como('00000000-0000-0000-0000-0000000000bb'); set local role authenticated;
update rep_estado set dados = jsonb_set(dados, '{reps}', (select jsonb_agg(case when e->>'id'='r2' then e || '{"orcStatus":"APROVADO"}' when e->>'id'='r1' then e || '{"orcStatus":"REPROVADO","orcValor":"9,00"}' else e end) from jsonb_array_elements(dados->'reps') e)) where id='pecem';
select pg_temp.campo('r2','orcStatus') r2_status, pg_temp.campo('r1','orcStatus') r1_status, pg_temp.campo('r1','orcValor') r1_valor; rollback;

\echo '--- T12 usuário troca 5 reparos por 5 novos (mesma contagem): deve ser RECUSADO'
begin; select pg_temp.como('00000000-0000-0000-0000-0000000000bb'); set local role authenticated;
update rep_estado set dados = jsonb_set(pg_temp.sem(array['r2','r3','r4','r5','r6']), '{reps}', pg_temp.sem(array['r2','r3','r4','r5','r6'])->'reps' || '[{"id":"n1"},{"id":"n2"},{"id":"n3"},{"id":"n4"},{"id":"n5"}]'::jsonb) where id='pecem'; rollback;

\echo '--- T13 gravação comum de usuário (editar descrição de 1 reparo): deve PASSAR'
begin; select pg_temp.como('00000000-0000-0000-0000-0000000000bb'); set local role authenticated;
update rep_estado set dados = jsonb_set(dados, '{reps}', (select jsonb_agg(case when e->>'id'='r3' then e || '{"desc":"nova"}' else e end) from jsonb_array_elements(dados->'reps') e)) where id='pecem';
select pg_temp.campo('r3','desc') descricao; rollback;

\echo '--- T14 usuário grava na tabela antiga da Central: deve ser RECUSADO'
begin; set local role authenticated; insert into reparo_central_reparos values (1); rollback;

\echo '--- T15 anon chama função de gatilho: deve ser RECUSADO'
begin; set local role anon; select has_function_privilege('anon','public.rep_guardar_historico()','execute') anon_pode; rollback;
