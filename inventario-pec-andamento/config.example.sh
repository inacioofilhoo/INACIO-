# Modelo de configuração local do instalador do módulo Andamento.
# Copie para config.local.sh (ignorado pelo git) e preencha com os dados do seu projeto:
#   cp config.example.sh config.local.sh
# Nunca faça commit do config.local.sh: o repositório é público.

# ID do projeto Apps Script (Editor → Configurações do projeto → ID do script; é o "scriptId" do .clasp.json)
SCRIPT_ID="COLE_AQUI_O_SCRIPT_ID"

# ID da implantação do app da web que já está em uso (começa com AKfy). O instalador atualiza esta
# mesma implantação, então o link do app não muda.
DEP_ID="COLE_AQUI_O_ID_DA_IMPLANTACAO"

# Opcional: link da planilha, só para referência.
PLANILHA_URL=""

# Opcional: resultado esperado do teste, mostrado para comparação (ex.: "1ª rodada N 100 · D1 100 · D2 100 · D3 100").
ESPERADO_TESTE=""
