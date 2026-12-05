# Escopo acadêmico mínimo — APO2

**Atualização:** 2026-12-05
**Repositório:** [`osacra/apo2`](https://github.com/osacra/apo2)
**Base:** commit `ca8215983982baccab4cf19d91fdacff1d94c4eb` (main, limpo e sincronizado).

## Objetivo

Entregar uma aplicação pequena e demonstrável para os requisitos acadêmicos: Java com o ZTF_J2EE, frontend separado em React, chamadas assíncronas Axios/AJAX, HTTP/JSON, responsabilidades orientadas a objetos e persistência PostgreSQL. A auditoria do TCC continua como referência de contexto, mas este recorte **não** é uma reconstrução integral do sistema Django.

## Estado existente e decisão de escopo

| Requisito | Estado antes deste incremento | Próximo passo necessário |
|---|---|---|
| Java + ZTF_J2EE | Controller-base, Router, JsonResponse e `GET /api/health` funcionam no Tomcat 9. | Acrescentar controllers APO2 usando o mesmo Router. |
| React separado | Fontes React/Vite estão em `frontend/`; o build é empacotado como arquivos estáticos no WAR. | Reaproveitar o shell, estilos e o componente/padrão de estado existente. |
| Axios/AJAX + HTTP/JSON | Axios consulta health e o endpoint responde envelope JSON. | Consumir endpoints de domínio nos quatro fluxos e testar requests/respostas reais. |
| React apresenta JSON | A tela atual apresenta o JSON da saúde da API. | Apresentar motoristas e a solicitação persistida. |
| Orientação a objetos | A prova inicial contém `HealthController`, mas não camadas de domínio. | Separar modelos, Service, Repository e Controller sem introduzir arquitetura adicional. |
| PostgreSQL | O driver e uma conexão JDBC isolada foram provados; não há schema nem CRUD persistente. | Criar migration PostgreSQL e testar criação/leitura de registros em banco temporário. |

## Recorte funcional

1. **Consultar motoristas:** `GET /api/motoristas`.
2. **Cadastrar motorista:** `POST /api/motoristas`, JSON mínimo `{ "nome": "...", "cpf": "..." }`.
3. **Criar solicitação:** `POST /api/solicitacoes-liberacao`, JSON `{ "motoristaId": 1, "finalidade": "..." }`.
4. **Consultar resultado:** `GET /api/solicitacoes-liberacao/{id}` retorna a solicitação persistida, inclusive o estado atual.

O modelo PostgreSQL inicial terá `motoristas` (id, nome, CPF normalizado/único) e `solicitacoes_liberacao` (id, motorista, finalidade, estado, instante de criação), com chave estrangeira. O único estado implementado nesta etapa será `SOLICITADA`: “resultado” significa o estado persistido e a confirmação de recebimento, **não** uma decisão de aprovação. Assim não se inventa nem se simula R01–R05, aprovação automática/manual, veículo, transportadora ou histórico.

A validação do CPF nesta demonstração limita-se à normalização e formato definidos na implementação; não substituirá uma validação completa de identidade. Os registros são de demonstração, sem autenticação ou tenant. Não usar dados pessoais reais.

## Responsabilidades técnicas

- **React:** formulários e apresentação das respostas JSON; não contém autoridade de persistência ou decisão de domínio.
- **Controller ZTF:** HTTP, extração de payload/ID da rota, códigos HTTP e envelope `JsonResponse`.
- **Service:** validações e casos de uso (cadastrar/listar motorista; criar/consultar solicitação).
- **Repository:** SQL parametrizado, persistência e mapeamento de linhas para objetos de domínio.
- **PostgreSQL:** constraints básicas (CPF único, FK, campos obrigatórios, estado permitido). Uma migration SQL versionada cria o schema de demonstração.

Para o pequeno volume acadêmico, o acesso JDBC será por conexão curta por operação, fechada com try-with-resources, configurada por variáveis `PG*`. Não usar `DBConnection.getStaticConnection()` no domínio: o probe provou conectividade, mas o mapa global devolve uma conexão compartilhada e não é um pool seguro por requisição. Não se introduzirá pool nesta entrega; a limitação deve ficar documentada.

## Etapas e disciplina de entrega

1. **Escopo/documentação:** registrar este recorte e deixar claro que ele supersede a proposta anterior de reconstrução ampla, preservando a auditoria como referência. Commit documental pequeno.
2. **Persistência:** migration V1, conexão JDBC curta, modelos, repositories e services; testes com PostgreSQL temporário, inclusive unicidade/FK e round-trip. Commit após testes.
3. **API:** endpoints no ZTF Router, envelopes/códigos HTTP e validação dos payloads; smoke HTTP contra Tomcat e PostgreSQL temporários para os quatro casos de uso. Commit após testes.
4. **Interface:** ampliar a página React existente com cadastro/lista de motoristas e criação/consulta de solicitação, usando Axios e mantendo o contexto `/apo2`; testes de sucesso, validação e erro. Commit após testes.
5. **Fechamento:** executar teste integrado, atualizar a matriz de evidências abaixo e documentar limitações. Commit e push finais, sempre fast-forward e com identidade Git `osacra`.

Cada etapa é pequena, revisada e publicada em `main` somente após seus testes; não se reescreve histórico nem se misturam módulos fora do recorte.

## Matriz de aceite e evidências

| Requisito do professor | Implementação prevista | Evidência a registrar após execução | Estado inicial |
|---|---|---|---|
| Backend Java com ZTF_J2EE | Controllers APO2 herdam `controllers.Controller`, usam Router/JsonResponse. | Build Java e requests HTTP no Tomcat 9. | Parcial: health aprovado; domínio pendente. |
| Frontend separado em React | Código em `frontend/`, build Vite separado, servido pelo WAR. | Build Vite e teste HTTP da raiz/assets. | Parcial: shell atual aprovado; fluxo de domínio pendente. |
| AJAX/Axios assíncrono | Métodos Axios para listar/cadastrar motoristas e criar/consultar solicitação. | Teste real HTTP do serviço e teste de UI. | Parcial: health implementado; domínio pendente. |
| HTTP e JSON | Contratos dos quatro endpoints, envelope do ZTF. | Códigos, corpos e erros verificados no smoke. | Parcial: health aprovado; endpoints de domínio pendentes. |
| React consome e exibe JSON | Lista, detalhe/estado, respostas e erros apresentados na tela. | Testes React com payloads reais/de contrato e smoke end-to-end. | Parcial: health exibido; domínio pendente. |
| Orientação a objetos/separação | Modelo, Service, Repository e Controller com responsabilidades explícitas. | Testes de unidade/integrados e revisão do pacote Java. | Pendente para domínio. |
| PostgreSQL persistente | Migration V1, JDBC parametrizado, consultas e transações curtas. | Banco temporário: INSERT e SELECT do motorista e da solicitação após commit; constraints negativas. | Parcial: conexão isolada aprovada; schema/CRUD pendentes. |

## Fora do escopo

Autenticação, papéis, multiempresa/tenant, veículos, transportadoras, vínculo motorista–transportadora, avaliação R01–R05, decisão manual, emissão/revogação/expiração/utilização de liberação, histórico append-only, auditoria completa, entidade de ajudante e operação em produção. O projeto não alegará equivalência funcional com o TCC original.
