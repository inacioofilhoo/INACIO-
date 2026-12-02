# Processo de mudança · warehousepecem (Lovable)

Vale para qualquer mudança no app, a partir de 02/12/2026. As mesmas regras estão gravadas no **Knowledge do projeto** no Lovable, então o agente do Lovable também as segue.

## Papéis

| Quem | Faz |
|---|---|
| **Inácio** (dono) | Pede a mudança, decide custo e autoriza cada publicação. Único que diz "pode publicar". |
| **Claude** | Escreve o pedido, envia pelo chat do Lovable, confere o resultado (diff, testes, consultas só de leitura no banco) e registra. |
| **Agente do Lovable** | Executa só o que foi pedido e informa os arquivos alterados e o resultado de tipos, testes e build. |
| **Euller** (administrador reserva) | Assume a aprovação de publicações se o Inácio não estiver disponível. |
| **TI** | Recebe o registro das mudanças e o backup mensal; decide homologação e destino do backup. |

## Fluxo

1. **Pedido por escrito**, com o que muda, o que não pode mudar e como conferir.
2. **Uma ferramenta por vez.** Só o chat principal do Lovable. A extensão de navegador nunca roda junto: em 16/11 ela sobrescreveu o trabalho do chat.
3. **Banco:** só por migração nova em `drizzle/migrations/`. Migrações só acrescentam e nunca apagam dados. Antes de aplicar, a migração é testada num PostgreSQL local com réplica das tabelas e gatilhos (ver `testes-locais/`).
4. **Conferência:**
   - o diff tem só os arquivos combinados;
   - verificação de tipos, testes e build rodaram;
   - consultas só de leitura confirmam que o banco ficou como esperado (contagens antes e depois);
   - qualquer mudança feita por conta própria do agente é revertida. Exemplo: o `?? {}` de 02/12.
5. **Publicação** só depois do "pode publicar" do Inácio, ou do Euller na ausência dele.
6. **Teste depois de publicar**, curto e combinado antes.
7. **Registro** no `PLANO.md` (ou num arquivo novo por mudança): data, commit, o que mudou, resultado dos testes e créditos gastos.

## Regras fixas

- Não tocar em Aplicação Direta nem em Análise de Estoque sem pedido explícito.
- Nunca gravar valor padrão vazio nos dados dos reparos (`rep_estado`).
- Segredos só pela ferramenta de gerar segredo do Lovable ou pelo painel de segredos. O valor nunca passa pelo chat nem vai para arquivo.
- `public/reparos-externos.html` só muda por patch autorizado. **Atenção:** ele tem uma política de segurança (CSP) com o hash de cada `<script>`. Qualquer edição nos scripts sem recalcular os hashes faz o app parar. Para uma versão nova do Raphael, rode de novo `html-raphael/aplicar_patch.py`.

## O que ainda falta (decisão da TI)

- **Homologação com banco separado.** O rascunho do Lovable usa o banco de produção e não serve. A alternativa é uma cópia do projeto com banco próprio, que o Inácio decidiu não criar por enquanto. Até lá, o teste prévio é o PostgreSQL local para migrações, mais a conferência do diff antes de publicar.
