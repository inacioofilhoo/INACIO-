# Correções de segurança · Controle de Reparos Externos

Revisão de 01/12/2026, feita só com leitura no projeto warehousepecem (commit `4fcad8a`) e no banco real. Nada foi alterado no app nem no banco.

## Execução em 02/12/2026

| Etapa | Commit no Lovable | Situação |
|---|---|---|
| Migração 0031 no banco real | `33dc467` | **Aplicada e conferida** com consultas só de leitura: 6 gatilhos, ninguém apaga a linha inteira, Central antiga só leitura, 149 reparos e 42 aprovados intactos. **Já vale em produção**, porque o banco é o mesmo. |
| Correção indevida do Lovable na ponte (`m.data ?? {}`) | `33dc467` | Desfeita em `d5b54ce` |
| Segredo `REP_LINK_SECRET` | sem commit | Gerado pela ferramenta do Lovable, com 64 caracteres. O valor não passou pelo chat. |
| Código: segredo próprio, limite de 10 uploads, recusa de dados vazios | `d5b54ce` | Diff conferido. Tipos sem erro e build ok. Testes: 191 aprovados, 2 falhas antigas de cadastro público e 98 pulados. **Falta publicar.** |

Créditos gastos: cerca de 4,6 mais o custo da migração.

**Publicação em 02/12 (deploy `438c34c1`), feita com autorização do Inácio.** O teste da página pública mostrou "Link inválido ou expirado." e gravou 3 tentativas, às 12:53:01, 12:53:08 e 12:53:12 UTC. A página pública funciona. Cada tentativa virou uma linha separada, com 1 tentativa cada: **a hospedagem não entrega o IP verificável (`request.cf`) e o bloqueio por origem está desligado.** Este é o único item de segurança do código que continua aberto.

**Risco aceito pelo Inácio em 02/12/2026.** O token do link tem 256 bits aleatórios, então adivinhar um link é inviável mesmo sem limite de tentativas. O limite de 10 uploads e de 5 propostas por link continua valendo.

O Lovable investigou (1 crédito, sem alterar código; só gravou `.lovable/plan.md`, commit `d45cada`):
- o `getRequest()` devolve o mesmo Request que o servidor recebe, então o `cf` já chega ausente ao app;
- a produção usa o preset `cloudflare-module` ou o `lovable-fetch-bundle`, e não dá para saber qual sem um diagnóstico em produção;
- não está confirmado se o cabeçalho `cf-connecting-ip` pode ser forjado nessa hospedagem.

Para reabrir: aprovar o diagnóstico temporário descrito em `.lovable/plan.md` no projeto. São 2 publicações e cerca de 3 a 6 créditos.

## Itens que não eram código (02/12/2026, tarde)

| Item | O que foi feito | Situação |
|---|---|---|
| Administrador reserva | Euller incluído em `rep_admins` e com o papel de gestor, por consulta direta no banco | **Feito** e conferido |
| Backup dos arquivos | Migração 0032: histórico de 180 dias para os arquivos de escopo. Roteiro do backup mensal em `BACKUP.md` (o app já tem "Baixar backup (.json)", que inclui os arquivos) | **Feito** no banco. O backup mensal depende de um administrador rodar e de a TI indicar a pasta. |
| Revisão do HTML do Raphael | Leaflet servido do próprio site, `esc()` no nº da PR, `postMessage` restrito à origem, CSP com hashes e Euller nos textos. Testado no Chromium: 15 telas iguais e ataque de XSS bloqueado. Relatório em `html-raphael/RELATORIO-RAPHAEL.md` | **Publicado** em 02/12 (deploy `2f9b51b0`, commit `a08ddf7`), falta o teste no site real |
| Processo de mudança | `PROCESSO-DE-MUDANCA.md`, com as mesmas regras gravadas no Knowledge do projeto no Lovable | **Feito** |
| Homologação | O rascunho do Lovable usa o banco de produção e não isola nada. A cópia com banco próprio foi recusada por enquanto. O rascunho de teste foi descartado. | **Pendente**, decisão da TI |

Créditos desta etapa: 2,4.

## 1. O que a conferência mostrou

| Risco | Situação real | O que fazer |
|---|---|---|
| **N1 (novo)** Exclusão em massa | **Falha confirmada.** "Só administradores apagam 5 ou mais reparos ou restauram backup" é checado só no navegador. Os 12 usuários do módulo, inclusive engenharia, conseguem gravar direto no banco e apagar todos os reparos, ou apagar a linha `rep_estado` inteira. | Migração 0031 |
| **N2 (novo)** Orçamento aprovado editável | **Falha confirmada.** Depois de APROVADO, número, valor, data e PDF do orçamento podiam ser trocados por uma gravação comum. A trava 0029 protege só o status e quem aprovou. | Migração 0031 |
| R3 `ilike` no administrador | **Corrigido em 30/11**, com comparação exata no gatilho e na ponte. | Nada |
| R5 Chave de serviço como HMAC | **Confirmado.** É usada para o hash de origem e para derivar o token do link. | Prompt 2, item 1 |
| R4 Página pública | Validação de PDF existe (tipo, tamanho e assinatura `%PDF`). **Não há limite de uploads por link**, e o bloqueio por origem ainda não foi testado em produção. | Prompt 2, item 2, e teste da seção 3 |
| R6 Bucket público | **Não procede.** `reparo-anexos` é privado, aceita só PDF, JPG e PNG, até 10 MB. | Nada |
| R10 Resíduos | Tabelas `reparo_central_*` vazias e ainda graváveis; funções de gatilho executáveis por anônimo. | Migração 0031 |
| R7 Edição simultânea | Mitigado: a ponte grava só se a versão não mudou e, se mudou, junta as alterações. | Nada |
| R9 Backup | O estado tem 300 versões e 120 fotos diárias no próprio banco. Arquivos de escopo e propostas não têm cópia. | Decisão de TI |

Observações:

- **O iframe não pode ganhar `sandbox`.** A ponte precisa acessar o documento do app para aplicar o tema; com `allow-same-origin`, o `sandbox` não protege nada. O controle do R2 é revisar o HTML do terceiro. Não consegui baixar o HTML daqui porque a rede bloqueou.
- **Fora do escopo, mas grave:** o `MUDANCAS.md` do projeto registra a senha do módulo Análise no código do navegador. Não mexi nisso, pela regra de não tocar na Análise.

## 2. Ordem de aplicação

1. **Prompt 1 (banco):** cole `PROMPT-1-banco.txt` no chat do Lovable, com o conteúdo de `0031_rep_travas_seguranca.sql` no lugar indicado. Custo estimado de 1 a 3 créditos.
2. **Segredo:** cadastre `REP_LINK_SECRET` nos segredos do projeto no Lovable, com um valor aleatório de pelo menos 64 caracteres. Não cole o valor no chat. **Precisa vir antes do passo 3**, senão a página do fornecedor para de funcionar.
3. **Prompt 2 (código):** cole `PROMPT-2-codigo.txt`. Use só o chat do Lovable, nunca junto com a extensão.
4. Confiro o resultado (diff, testes e consultas só de leitura) e aviso você.
5. Você publica.

## 3. Testes depois de publicar

- **Bloqueio por origem:** abra 3 vezes, da mesma rede, `https://warehousesystem.lovable.app/fornecedor/reparo/0000`. Eu consulto a tabela de tentativas. Se aparecer uma linha com 3 tentativas, o bloqueio funciona. Se aparecerem 3 linhas com 1 tentativa cada, a hospedagem não entrega o IP e o limite está desligado.
- **Link existente:** gere de novo o link de um reparo que já tinha link. Ele deve continuar o mesmo (compatibilidade com o segredo antigo).
- **Exclusão:** um usuário não administrador tenta apagar 5 reparos de uma vez e recebe a mensagem de recusa.

## 4. Limites que continuam

- Um usuário comum ainda pode apagar até 4 reparos por gravação, várias vezes. O histórico de versões permite recuperar.
- Alterar o valor de um orçamento aprovado não dá erro: o banco mantém o valor antigo, igual à trava 0029. A tela só mostra o valor certo depois de recarregar.
- Itens que não são código: ambiente de homologação (R1), revisão do HTML de terceiro (R2), processo de mudança (R8), backup de arquivos (R9) e administrador de reserva (R11).

## 5. Testes locais da migração

`testes-locais/` tem uma réplica mínima do banco (Supabase simulado, gatilho 0029 atual, 10 reparos) e 15 casos. Todos passaram no PostgreSQL 16, e a migração foi reaplicada sem erro.

| Caso | Resultado |
|---|---|
| Usuário apaga 4 reparos | Passa |
| Usuário apaga 5, troca 5 por 5 novos ou grava sem lista | Recusado |
| Exemplo não conta no limite | Passa |
| Usuário apaga a linha inteira | Sem permissão |
| Administrador apaga 6 | Passa |
| Usuário troca valor ou remove número do aprovado | Valor e número originais mantidos |
| Usuário preenche campo vazio do aprovado | Passa |
| Usuário muda valor de reparo não aprovado | Passa |
| Função do servidor retorna orçamento | Passa |
| Trava 0029 continua valendo | Passa |
| Edição comum de 1 reparo | Passa |
| Gravação em tabela antiga da Central | Sem permissão |
| Função de gatilho executável por anônimo | Não |
