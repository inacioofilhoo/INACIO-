# Backup · Central de Reparos Externos

## O que já existe dentro do banco

| Dado | Proteção | Por quanto tempo |
|---|---|---|
| Reparos (`rep_estado`) | Uma cópia a cada gravação em `rep_historico` | Últimas 300 gravações |
| Reparos (`rep_estado`) | Uma foto por dia em `rep_historico_diario` | 120 dias |
| Alterações campo a campo | `rep_alteracoes` (quem, quando, antes e depois) | Sem limite |
| Arquivos de escopo (`rep_arquivos`) | **Novo, migração 0032:** versão anterior guardada em `rep_arquivos_historico` a cada substituição ou exclusão | 180 dias |
| Apagar a linha dos reparos ou 5 ou mais reparos de uma vez | Bloqueado no banco para quem não é administrador (migração 0031) | — |

Isso protege contra erro ou má-fé de usuário. **Não protege contra perda da plataforma** (Lovable/Supabase). Para isso existe o backup mensal abaixo.

## Backup mensal fora do Lovable (5 minutos)

**Quem:** um administrador do módulo (Inácio, Raphael ou Euller). **Quando:** todo dia 1º, ou antes de qualquer mudança grande.

1. Entre no app e abra **Reparos Externos → 11 Parâmetros e backup**.
2. Clique em **Baixar backup (.json)**. O arquivo traz todos os reparos, parâmetros, bases e os arquivos de escopo.
3. Guarde o arquivo na pasta de rede ou no SharePoint corporativo que a TI indicar. **Não use Drive ou e-mail pessoal**, porque o arquivo tem dados da empresa e de fornecedores.
4. Mantenha pelo menos os 12 últimos meses.

## Como restaurar um arquivo de escopo apagado ou substituído

Peça ao Claude ou rode pelo chat do Lovable. A consulta abaixo só lê:

```sql
-- versões guardadas de um arquivo (troque o nome)
select hist_id, id, nome, operacao, guardado_em from rep_arquivos_historico
 where nome ilike '%parte-do-nome%' order by guardado_em desc;
```

Para restaurar uma versão, escolha o `hist_id` e rode o comando abaixo. Ele grava no banco, e a versão atual vai para o histórico antes de ser trocada:

```sql
insert into rep_arquivos (id, nome, mime, b64, atualizado_por)
select id, nome, mime, b64, atualizado_por from rep_arquivos_historico where hist_id = 123
on conflict (id) do update set nome = excluded.nome, mime = excluded.mime, b64 = excluded.b64;
```

Depois, quem estiver com o app aberto precisa recarregar a página para ver o arquivo.

## Como restaurar os reparos

- **Até 300 gravações atrás ou 120 dias:** pelas tabelas `rep_historico` e `rep_historico_diario`, com ajuda do Claude.
- **Antes disso:** pelo arquivo do backup mensal, usando **Restaurar backup** na mesma tela. Só administradores podem.
