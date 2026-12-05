# APO2 — aplicação acadêmica mínima

APO2 é uma demonstração acadêmica pequena, inspirada no tema do TCC em [`osacra/tcc`](https://github.com/osacra/tcc), para evidenciar Java com ZTF_J2EE, React, Axios/AJAX, HTTP/JSON, orientação a objetos e persistência PostgreSQL. **Este repositório não reconstrói nem pretende equivaler funcionalmente ao TCC completo.** O repositório `osacra/tcc` é apenas referência de contexto e não foi alterado.

## Recorte funcional

A aplicação permite consultar e cadastrar motoristas, criar solicitações de liberação e consultar uma solicitação persistida por ID:

| Operação | Endpoint | Resultado |
|---|---|---|
| Listar motoristas | `GET /api/motoristas` | JSON com `{id,nome,cpf}`. |
| Cadastrar motorista | `POST /api/motoristas` | Recebe `{nome,cpf}`; responde `201`, `400` para dados inválidos e `409` para CPF duplicado. |
| Criar solicitação | `POST /api/solicitacoes-liberacao` | Recebe `{motoristaId,finalidade}`; responde `201` e grava o estado `SOLICITADA`. |
| Consultar solicitação | `GET /api/solicitacoes-liberacao/{id}` | Responde `200` com os dados persistidos ou `404` se não encontrada; ID inválido retorna `400`. |
| Saúde da API | `GET /api/health` | Endpoint técnico preservado. |

O envio da solicitação confirma apenas o recebimento e não decide aprovação ou reprovação. O fluxo não simula regras R01–R05, autorização de acesso, veículos, transportadoras ou histórico.

## Arquitetura

- **Backend:** Java 21 sobre o Router, `Controller` e `JsonResponse` do ZTF_J2EE do professor, executado em Tomcat 9 (`javax.servlet`). Controllers, Services, Repositories e modelos separam HTTP, validação, casos de uso e persistência.
- **Frontend:** fontes e toolchain React/Vite ficam em `frontend/`; os serviços Axios usam caminhos relativos e enviam/recebem JSON. Para esta demonstração, os assets compilados são empacotados no WAR e servidos pelo mesmo Tomcat, no contexto `/apo2`; o código-fonte é separado, mas a hospedagem não é independente.
- **Persistência:** PostgreSQL via JDBC, `PreparedStatement` e conexões curtas por operação configuradas por `PGHOST`, `PGPORT`, `PGDATABASE`, `PGUSER` e `PGPASSWORD`. A migration transacional V1 cria as tabelas e registra a versão em `apo2_schema_migrations`; o app não migra o banco automaticamente.
- **Limites de segurança:** a demonstração não tem autenticação, autorização, tenant nem proteção para dados pessoais. CPF é validado por formato/normalização, não por checksum. Use somente dados sintéticos e banco local/de teste; não exponha esta aplicação na internet nem a use em produção.

## Estado e evidências de validação

A implementação do recorte mínimo foi compilada e testada localmente com JDK 21, Tomcat 9.0.124, PostgreSQL 16.15 e Chromium:

- `backend/scripts/build-war.sh`: WAR produzido; 36 classes Java compiladas e assets Vite incluídos.
- `backend/src/test/java/apo2/service/Apo2ValidationTest.java`: passou com assertions habilitadas.
- `backend/src/test/java/apo2/service/Apo2PostgresRepositoryTest.java`: passou contra PostgreSQL temporário; cobriu CPF único, FK e leitura round-trip da solicitação com estado `SOLICITADA`.
- `backend/scripts/smoke-domain.sh`: passou contra PostgreSQL e Tomcat temporários; verificou os endpoints com HTTP `201`, `200`, `400`, `404` e `409`, além do bundle React/Assets.
- O Chromium headless executou o bundle e exibiu um motorista criado pela API real via Axios (`browser_react_axios_api=passed`).
- `cd frontend && npm test`: **7 testes Vitest aprovados**.

Os testes de integração criaram um cluster e dados sintéticos descartáveis; não usam o cluster PostgreSQL padrão. A matriz requisito→implementação→evidência está em [docs/escopo-academico.md](docs/escopo-academico.md).

## Executar o smoke de domínio

Dependências: JDK 21, Node.js/npm, Tomcat 9, PostgreSQL, `psql`, `curl` e Python 3. Chromium é opcional, mas habilita a verificação React/Axios em navegador. Extraia o ZIP do framework do professor para uma pasta local `ProjetoExemplo`; não copie o framework proprietário/demonstrativo para o repositório público.

Crie um banco **isolado** cujo nome termine em `_test`, configure as variáveis localmente e execute:

```sh
export ZTF_FRAMEWORK_HOME="/caminho/para/ProjetoExemplo"
export TOMCAT_HOME="/caminho/para/apache-tomcat-9"
export PGHOST=127.0.0.1 PGPORT=5432 PGDATABASE=apo2_test PGUSER=apo2
export PGPASSWORD="(fornecida localmente, fora do repositório)"
export APO2_ALLOW_DB_TESTS=yes
backend/scripts/smoke-domain.sh
```

O smoke aplica V1 se ainda não estiver registrada, compila o WAR, executa os testes Java, inicia um Tomcat temporário numa porta livre, verifica a API e tenta carregar a lista real no Chromium. Os registros sintéticos criados pelo teste são removidos ao final. Consulte [backend/README.md](backend/README.md) para build, configuração, migration e endpoints.

## Documentação

- [Escopo acadêmico mínimo, limites e matriz de evidências](docs/escopo-academico.md)
- [Análise histórica do TCC e decisão de não reconstruí-lo integralmente](docs/analise-inicial-tcc.md)
- [Validação anterior do framework ZTF_J2EE](docs/validacao-framework.md)
- [Instruções detalhadas do backend](backend/README.md)
