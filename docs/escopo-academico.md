# Escopo acadêmico mínimo — APO2

- **Atualização:** 2026-12-05
- **Repositório:** [`osacra/apo2`](https://github.com/osacra/apo2)
- **Decisão de escopo publicada:** commit `20bb34e95ed6f3f87fd2e57c982bab7ea22db404`. A base técnica anterior era `ca8215983982baccab4cf19d91fdacff1d94c4eb`.

## Objetivo e limites

Entregar uma aplicação pequena e demonstrável para evidenciar Java com ZTF_J2EE, frontend React, chamadas assíncronas Axios/AJAX, HTTP/JSON, responsabilidades orientadas a objetos e persistência PostgreSQL. O TCC em [`osacra/tcc`](https://github.com/osacra/tcc) permanece apenas como referência de tema e contexto; este recorte **não** reconstrói nem alega equivalência funcional com o sistema Django completo.

Não alterar `osacra/tcc`, migrar todos os módulos ou implementar autenticação, papéis, tenant, veículos, transportadoras, vínculo motorista–transportadora, avaliação R01–R05, decisão manual, emissão/revogação/expiração/utilização de liberação, histórico completo ou ajudantes. A solicitação nasce em `SOLICITADA`; consultar o resultado significa ler o estado persistido. O sistema não inventa aprovação ou reprovação.

## Estado que existia antes do incremento

| Requisito | Estado inicial | Lacuna a preencher |
|---|---|---|
| Java + ZTF_J2EE | Controller-base, Router, JsonResponse e `GET /api/health` funcionavam no Tomcat 9. | Controllers APO2 e endpoints de domínio. |
| React separado | Fontes React/Vite já ficavam em `frontend/`; assets eram empacotados no WAR. | Fluxos de domínio usando os serviços HTTP. |
| Axios/AJAX + HTTP/JSON | Axios consultava health e o endpoint respondia envelope JSON. | Chamadas de domínio e seus contratos. |
| Orientação a objetos | Havia `HealthController`, mas não camadas de domínio. | Modelos, Service e Repository. |
| PostgreSQL | Driver e conexão JDBC haviam sido provados; não existia schema APO2. | Migration e CRUD persistente. |

## Recorte funcional entregue

1. `GET /api/motoristas`: consulta motoristas persistidos.
2. `POST /api/motoristas`: recebe `{ "nome": "...", "cpf": "..." }`, normaliza e valida formato do CPF, impede duplicidade.
3. `POST /api/solicitacoes-liberacao`: recebe `{ "motoristaId": 1, "finalidade": "..." }`, valida motorista existente, grava finalidade e estado inicial `SOLICITADA`.
4. `GET /api/solicitacoes-liberacao/{id}`: busca e devolve a solicitação persistida, incluindo estado, finalidade, motorista e data.

A migration PostgreSQL V1 cria `motoristas` e `solicitacoes_liberacao`, com chave primária/estrangeira, CPF único, constraints de campos obrigatórios e estado permitido. `apo2_schema_migrations` registra a versão aplicada. `backend/scripts/migrate-postgres.sh` aplica a migration atomicamente e não repete uma V1 já registrada. O app não altera o banco automaticamente.

## Responsabilidades e implantação

- **React/Vite:** formulários, lista, confirmação e consulta; o código-fonte e a toolchain estão separados em `frontend/`. Para este recorte, a saída do build é empacotada no WAR e servida pelo mesmo Tomcat no contexto `/apo2`, não hospedada independentemente.
- **Axios:** requisições assíncronas para os paths relativos `api/motoristas` e `api/solicitacoes-liberacao`, com JSON.
- **Controllers ZTF:** extração de payload/ID, envelopes JSON e status HTTP (`201`, `200`, `400`, `404`, `409` e `500`); não criam regras de aprovação.
- **Services:** validação de CPF por formato, nome, finalidade e IDs, mais os casos de uso do recorte.
- **Repositories:** SQL parametrizado, JDBC e mapeamento de linhas para modelos.
- **PostgreSQL:** persistência e constraints. Cada operação abre/fecha conexão JDBC curta por `try-with-resources`, configurada por `PGHOST`, `PGPORT`, `PGDATABASE`, `PGUSER` e `PGPASSWORD`; não usa a conexão estática compartilhada `DBConnection.getStaticConnection()` e não introduz pool.

CPF não tem validação de checksum. Não use dados pessoais reais. A aplicação não tem autenticação, autorização avançada, isolamento multiempresa nem configuração para produção.

## Matriz — requisito do professor → implementação → evidência

| Requisito | Implementação | Evidência executada | Estado |
|---|---|---|---|
| Backend Java com ZTF_J2EE | Controllers APO2 herdam `controllers.Controller`, registram actions no Router e usam `JsonResponse`; Java 21, Tomcat 9. | `build-war.sh` compilou 36 classes; `smoke-domain.sh` despachou requests reais no Tomcat 9.0.124. | **Aprovado no recorte** |
| Frontend React separado | React/Vite e Axios em `frontend/`; assets incluídos no WAR para implantação no contexto `/apo2`. | Build Vite passou; raiz e assets responderam HTTP 200; Chromium executou a tela real. | **Aprovado no recorte** |
| AJAX/Axios assíncrono | Serviços Axios para listar/criar motorista e criar/consultar solicitação. | Chromium headless carregou a lista de motorista retornada pelo endpoint real; 7 testes Vitest cobrem fluxos de UI/contrato. | **Aprovado no recorte** |
| HTTP e JSON | Quatro endpoints de domínio documentados com envelope ZTF e validação de entrada/recursos. | Smoke verificou `201` criação, `200` consulta/lista, `400` CPF/ID inválidos, `404` recurso ausente e `409` CPF duplicado. | **Aprovado no recorte** |
| React consome e exibe JSON | Lista de motoristas, formulários e detalhe/estado da solicitação. | React/Axios apresentou no Chromium o motorista criado pela API real; Vitest aprovou 7/7 testes de interface. | **Aprovado no recorte** |
| Orientação a objetos/separação | Pacotes `model`, `service`, `repository` e `controllers`, com responsabilidades definidas. | `Apo2ValidationTest` passou; `Apo2PostgresRepositoryTest` passou e verifica unicidade, FK e round-trip persistido. | **Aprovado no recorte** |
| Persistência PostgreSQL | Migration transacional versionada, JDBC parametrizado, repositories e estado inicial restrito. | PostgreSQL 16 temporário: migration aplicada e reexecutada sem duplicar; integração verificou criação, consulta, `SOLICITADA`, CPF único e FK; dados de teste removidos. | **Aprovado no recorte** |

A validação integrada completa também executou `cd frontend && npm test`: **2 arquivos e 7 testes aprovados**. O build e smoke foram executados em ambiente temporário local; isso não equivale a teste de produção nem a aprovação acadêmica do professor.

## Etapas e disciplina de entrega

1. **Escopo/documentação:** recorte mínimo publicado em `20bb34e95ed6f3f87fd2e57c982bab7ea22db404`; a auditoria ampla continua apenas como referência histórica.
2. **Persistência e API:** implementadas; testes de validação, repositório e HTTP integrados aprovados.
3. **Interface:** implementada; build, Vitest e carregamento real via Chromium/Axios aprovados.
4. **Fechamento:** manter commits pequenos, fast-forward, identidade Git `osacra`, push somente de código testado e validar autoria/SHA remotos. A conclusão se limita ao escopo acima.

## Fora do escopo

Autenticação, papéis, multiempresa/tenant, veículos, transportadoras, vínculo motorista–transportadora, avaliação R01–R05, decisão manual, emissão/revogação/expiração/utilização, histórico append-only, auditoria completa, entidade de ajudante e operação em produção. O projeto não alegará equivalência funcional com o TCC original.
