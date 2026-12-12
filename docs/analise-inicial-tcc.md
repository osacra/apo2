# Análise inicial para reconstrução do TCC em Java + React + PostgreSQL

**Status:** auditoria documental inicial e proposta ampla de arquitetura. Em 2026-12-05, o objetivo foi reduzido para um recorte acadêmico; consulte [`docs/escopo-academico.md`](escopo-academico.md) para o escopo vigente. Este documento permanece como referência dos achados do snapshot, não como requisito para reconstruir todos os módulos. Não declara equivalência funcional.

## 1. Escopo, fontes e identificação do snapshot

O objetivo é consolidar requisitos observados nas cinco auditorias do sistema Django e os achados fornecidos após inspeção de `ProjetoExemplo.zip` (framework ZTF_J2EE), para orientar uma reconstrução em Java + React + PostgreSQL. O escopo inclui contas/tenancy, cadastros, solicitações e liberações, regras, histórico, schema PostgreSQL, testes e uma sequência inicial de integração. Não inclui codificação, execução de testes, implantação ou validação de compatibilidade do framework.

**Fontes usadas:** resultados JSON das cinco auditorias no pedido; achados verificados no ZIP ZTF_J2EE também fornecidos no pedido. As referências `caminho:linhas` abaixo reproduzem somente caminhos e faixas citados nessas auditorias; não foram inventadas linhas. Os achados do ZIP foram fornecidos como resumo sem referências de linhas, portanto são atribuídos a `ProjetoExemplo.zip` sem numeração artificial.

**Origem e snapshot:** repositório público [`osacra/tcc`](https://github.com/osacra/tcc), branch `main`; o HEAD clonado e o HEAD remoto foram conferidos iguais: `8991a9e32fcf5bac4a066054f0ef33013063820b`. As referências `caminho:linhas` abaixo correspondem a esse snapshot.

**Destino:** o repositório público [`osacra/apo2`](https://github.com/osacra/apo2) já existia e foi confirmado vazio no momento da inspeção. A análise inicial foi publicada no commit `9b4d95fb205ef9ba1cf8e8ed748305fc20aff099`; os resultados atuais de validação do framework estão registrados em `docs/validacao-framework.md`.

**Limite de validação:** as auditorias do TCC foram documentais/estáticas. Desde então, o código Java do exemplo foi compilado sem alterações com JDK 21.0.13.1 e Servlet API 4.0.1 (34 classes), e 65 asserts em 7 grupos sem dependência de banco passaram em cópia temporária. A suíte com banco, runtime HTTP/Tomcat, migração e integração PostgreSQL não foram executados. As regras descritas como confirmadas abaixo são as observadas no código/testes conforme as auditorias; propostas de tradução para Java/PostgreSQL continuam sendo decisões a validar.

## 2. Resumo executivo

O snapshot auditado é uma aplicação Django 5.2 configurada para PostgreSQL, organizada nos domínios `accounts`, `cadastros` e `liberacoes`. A organização é a fronteira de tenant; usuários têm um de cinco papéis; as entidades de negócio são escopadas pela organização. O domínio principal combina cadastros de motorista, transportadora, veículo e vínculo temporal com um fluxo de solicitação, avaliação automática, decisão manual opcional, emissão/revogação/expiração/utilização da liberação e histórico append-only.

A reconstrução deve preservar, no mínimo, isolamento multiempresa em consultas e relacionamentos, autorização de backend, regras de estado e atomicidade, restrições PostgreSQL, eventos de auditoria, validações de documentos e critérios de aceitação da suíte. A transição para Java deve migrar invariantes — não apenas telas e entidades — e usar React como cliente de uma API com autorização no servidor.

O ZTF_J2EE observado é um exemplo Servlet/JSP com `javax.servlet`, roteador com ACL, controladores/actions, envelopes JSON e auxiliares de request. O provisionador e `script.sql` observados são orientados a MySQL, apesar de existir perfil `pgsql`. O ZIP também contém uma rota de consulta sem sessão, configurações demonstrativas inseguras e uma conexão estática compartilhada sem pool real. Esses elementos não devem ser adotados por padrão. **As classes Java compilam e uma rota HTTP mínima do APO2 passou no Tomcat 9; isso ainda não demonstra suporte real a PostgreSQL, autenticação ou equivalência funcional com o TCC.**

## 3. Arquitetura observada e mapeamento proposto

### 3.1 Atual: Django

- `accounts`: usuário customizado baseado em `AbstractUser`, organização, papéis, autenticação, autorização, isolamento organizacional e gestão de usuários/organizações (`accounts/models.py:8-60, 87-109`; `accounts/permissions.py:9-56`; `accounts/views.py:60-165`).
- `cadastros`: transportadora, motorista, veículo e vínculo, validação e CRUD (`cadastros/models.py:18-121`; `cadastros/forms.py:7-92`; `cadastros/views.py:16-136`).
- `liberacoes`: estados, regras fixas R01–R05, avaliação, serviços transacionais, liberação e histórico (`liberacoes/estados.py:13-60`; `liberacoes/regras.py:30-193`; `liberacoes/services.py:33-335`).
- Views/templates entregam fluxos web server-rendered; migrações incluem SQL PostgreSQL para invariantes que não ficam restritas ao ORM (`liberacoes/migrations/0002_historico_imutavel.py:5-25`; `0004_integridade_multiempresa.py:31-117`; `0006_liberacao_exige_aprovacao.py:6-24`).
- PostgreSQL é backend fixo declarado, com hashers/validadores de senha e configurações de sessão/segurança (`config/settings.py:78-132`). A CI declarada usa PostgreSQL 16 e matriz Python 3.11–3.13 (`.github/workflows/ci.yml:27-49, 62-84`).

### 3.2 Proposta de responsabilidades para Java + React

| Camada proposta | Responsabilidade a preservar | Mapeamento conceitual; ainda não implementação |
|---|---|---|
| React | Formulários, revisão/submissão, filas, detalhes, histórico e apresentação condicional de ações conforme papel/estado. Validar UX sem tratar ocultação de controles como autorização. | Substitui templates Django; consumir API JSON. Não duplicar decisões de negócio como autoridade do cliente. |
| Java – API/controladores | Contratos HTTP, autenticação, validação de entrada, respostas de erro, aplicação das regras de acesso e escopo de tenant. | Equivalente conceitual às views/forms/mixins; confirmar como o ZTF_J2EE mapeia Router → Controller/Action e JsonResponse. |
| Java – serviços de domínio | Transações atômicas para envio/avaliação, decisão, revogação, expiração e utilização; máquina de estados; precedência das regras; eventos. | Equivalente conceitual aos serviços Django; manter fronteiras transacionais e bloqueio concorrente. |
| Java – persistência/repositórios | Queries sempre escopadas por organização, relações coerentes, locks e operações seguras com parâmetros preparados. | DBQuery do ZIP usa PreparedStatement para valores, mas identificadores/JOIN/raw concatenados precisam de allowlists internas (achado `ProjetoExemplo.zip`). |
| PostgreSQL + migrações | Restrições e triggers de integridade/imutabilidade/último administrador/aprovação, chaves, índices e dados iniciais versionados. | O exemplo não provisiona PostgreSQL de fato: provisionador e `script.sql` são MySQL segundo a auditoria do ZIP. Portar e testar explicitamente, por ferramenta de migração a decidir. |
| Autenticação | Sessão/token, hash de senha, logout e proteção CSRF conforme o mecanismo escolhido, sem usuário independente que perca papel/tenant. | Preservar usuário customizado e política do domínio; mecanismo de sessão/API ainda é decisão aberta. |

**Limite da proposta:** React/API é uma arquitetura-alvo solicitada, não uma arquitetura já presente no framework. A compatibilidade de servlets, versão `javax`/container, compilação, roteamento de API e integração PostgreSQL deve ser demonstrada com uma prova técnica pequena. O README do ZIP e o próprio conteúdo divergem em itens como presença de `web.xml`, caminho/container e drivers; confirmar no código extraído antes de confiar na documentação (`ProjetoExemplo.zip`, achados fornecidos sem linhas).

## 4. Matriz de entidades e relações

| Entidade | Campos/regras confirmados | Relações e integridade relevantes |
|---|---|---|
| Organização | Nome único global, ativa/inativa, data de criação (`accounts/models.py:8-18`). | Tenant de usuários e entidades de negócio. Criação via superadministrador e primeiro administrador numa operação atômica (`accounts/views.py:84-88`). |
| Usuário | Usuário customizado com campos de `AbstractUser`, papel, vínculo organizacional opcional; superadministrador sem organização e demais papéis com organização (`accounts/models.py:32-60`). | FK opcional à organização; constraint de consistência papel–organização. Último administrador ativo protegido por trigger PostgreSQL (`accounts/migrations/0002_ultimo_administrador.py:6-26`). |
| Transportadora | Nome, CNPJ opcional, ativa; nome único por organização (`cadastros/models.py:18-27`). | Pertence à organização; vinculada a veículos, vínculos e solicitações. Não há unicidade de CNPJ evidenciada. |
| Motorista | Nome, CPF, CNH, categoria/validade, telefone opcional, ativo; CPF único por organização (`cadastros/models.py:33-62`). | Pertence à organização; participa de vínculos e solicitações. CPF normalizado para dígitos e mascarado em listagem. |
| Veículo | Placa, transportadora, ativo; placa única por organização (`cadastros/models.py:65-85`). | Pertence à organização e a uma transportadora; coerência entre organizações validada no modelo e pelo teste de aplicação. |
| Vínculo motorista–transportadora | Início, fim opcional; fim não anterior ao início (`cadastros/models.py:93-121`). | Motorista/transportadora da mesma organização. A consulta de cobertura usa início ≤ início requerido e fim nulo ou ≥ fim requerido (`cadastros/models.py:87-90`). Sem unicidade/anti-sobreposição demonstrada. |
| Regra | Código, organização, ativa/demonstrativa; código único por organização (`liberacoes/models.py:138-179`). | Implementação é código fixo R01–R05, não motor de expressões (`liberacoes/regras.py:30-63`). |
| Solicitação | Solicitante, motorista, veículo, transportadora, finalidade, janela, estado, resultado automático e campos de decisão manual (`liberacoes/models.py:16-59`). | Pertence à organização; referências coerentes entre si. Pode ter zero ou uma liberação. |
| Avaliação de regra | Regra, solicitação, atendida, ação, justificativa e instante (`liberacoes/models.py:138-187`). | No máximo uma avaliação por solicitação/regra; mesmos tenant/relacionamentos. |
| Liberação | Estado, validade, dados de revogação (`liberacoes/models.py:78-130`). | Relação 1:1 com solicitação; somente solicitação aprovada pode sustentar emissão (trigger `liberacoes/migrations/0006_liberacao_exige_aprovacao.py:6-24`). |
| Histórico de evento | Tipo, descrição, justificativa/dados JSON, data, usuário opcional (`liberacoes/models.py:216-268`). | Relacionado à solicitação e opcionalmente liberação; imutável por ORM e trigger PostgreSQL. |

Não foi encontrada entidade de ajudante nos modelos, formulários, rotas, migração ou testes auditados (`cadastros/models.py:18-121`; resumo da auditoria de cadastros). Confirmar se “ajudante” significa motorista ou se é requisito novo; não criar equivalência sem decisão.

## 5. Requisitos funcionais confirmados

### Contas e cadastros

1. Superadministrador cria organização e primeiro administrador de forma atômica. Administrador da organização gere usuários somente no próprio tenant; o formulário não oferece papel superadministrador (`accounts/forms.py:27-94`; `accounts/views.py:84-140`).
2. Administrador pode editar nome, sobrenome, e-mail, papel, estado ativo e senha opcional de outros usuários, mas não pode alterar o próprio estado/papel; deve restar pelo menos um administrador ativo (`accounts/views.py:143-165`; `accounts/migrations/0002_ultimo_administrador.py:6-26`).
3. CRUD organizacional de transportadoras, motoristas, veículos e vínculos, limitado a administrador; listas paginam 25 registros e exclusão referenciada é bloqueada/recomendada inativação (`cadastros/views.py:16-84, 87-136`).
4. Normalizar CPF para dígitos e placa para caracteres alfanuméricos maiúsculos; validar dígitos verificadores de CPF/CNPJ, CNH numérica com 11 dígitos, categorias A/B/C/D/E/AB/AC/AD/AE e placa antiga/Mercosul (`cadastros/validators.py:11-58`; `cadastros/forms.py:28-92`). CNPJ é opcional; unicidade de CNPJ não confirmada.
5. Início/fim de vínculo: fim pode ser nulo e não preceder início. Não há evidência de impedir CNH vencida no cadastro, vínculos sobrepostos ou duplicados (`cadastros/models.py:87-121`).

### Solicitações e liberações

1. Solicitante revisa o pedido sem persistência; confirmação cria solicitação ligada ao solicitante/organização e conduz ao detalhe (`tests/test_solicitacoes.py:19-46`).
2. A solicitação valida janela crescente e futura, finalidade, relações e organização. O serviço também verifica papel, atividade e tenant (`liberacoes/services.py:82-160`; `tests/test_solicitacoes.py:58-137`).
3. Avaliação executa regras ativas da organização, registra cada resultado/justificativa e decide usando precedência: qualquer falha `REPROVAR`; sem isso, qualquer falha `ANALISE_MANUAL`; senão aprovação. Sem regra ativa bloqueia; código desconhecido provoca erro explícito (`liberacoes/regras.py:142-193`).
4. Aprovação automática ou manual cria uma única liberação com validade copiada da janela. Reprovação não cria liberação (`liberacoes/services.py:163-254`).
5. Apenas analista decide solicitação pendente; justificativa é obrigatória; aprovação manual após fim da janela é vedada, reprovação continua permitida (`liberacoes/services.py:222-254`).
6. Analista pode revogar liberação vigente com justificativa; expiração de liberações vigentes vencidas é idempotente; utilização é uma única transição para `UTILIZADA` (`liberacoes/services.py:260-335`). Não há rota de utilização nas URLs auditadas (`liberacoes/urls.py:5-13`).
7. Eventos cobrem criação/envio, avaliações, resultados, decisões, criação de liberação, uso, revogação e expiração. O estado intermediário `EM_AVALIACAO` não tem tipo de evento específico evidenciado (`liberacoes/services.py:163-216`; `liberacoes/models.py:223-270`).

## 6. Regras de negócio e transições de estado

### Solicitação

Transições confirmadas: `RASCUNHO → SOLICITADA → EM_AVALIACAO → APROVADA | REPROVADA | PENDENTE_ANALISE`; de `PENDENTE_ANALISE → APROVADA | REPROVADA`. `APROVADA` e `REPROVADA` são terminais. Transições inválidas/saltos são rejeitados pelo serviço (`liberacoes/estados.py:13-60`; `tests/test_estados.py:18-87`). Os valores de estado também têm checks no banco; não está evidenciado que o banco imponha todas as arestas.

### Liberação

Transições confirmadas: `VIGENTE → EXPIRADA | REVOGADA | UTILIZADA`; esses estados são terminais (`liberacoes/estados.py:13-60`; `tests/test_estados.py:18-87`). A janela exige fim posterior ao início e há estado permitido no banco (`liberacoes/models.py:78-130`; `liberacoes/migrations/0005_liberacao_liberacao_estado_valido_and_more.py:16-43`).

### Regras R01–R05 observadas

- **R01:** motorista pertence à organização e está ativo.
- **R02:** vínculo motorista–transportadora cobre a janela toda.
- **R03:** veículo pertence à organização, está ativo, corresponde à transportadora solicitada e a transportadora está ativa.
- **R04:** finalidade tem ao menos três caracteres; janela é válida e não encerrada.
- **R05:** validade da CNH cobre a data final da janela; regra explicitamente demonstrativa.

Predicados observados em `liberacoes/regras.py:66-130`. A checagem de CNH é inclusiva por data local conforme achados; fronteiras exatas de fuso/horário não foram fechadas pela suíte. Regras não são expressões configuráveis; regra ativa com código não implementado causa `LookupError` (`liberacoes/regras.py:142-193`).

## 7. Autenticação, autorização e isolamento multiempresa

### Identidade e autenticação

Papéis: `SOLICITANTE`, `ANALISTA`, `GESTOR`, `ADMINISTRADOR` (da organização) e `SUPERADMINISTRADOR` (plataforma), conforme modelo (`accounts/models.py:24-60`). O login usa username segundo o snapshot; login por e-mail não foi demonstrado. O hash de senha de produção é PBKDF2/PBKDF2SHA1 e há teste específico do prefixo PBKDF2, mas testes comuns reduzem o custo usando MD5 (`config/settings.py:78-102`; `tests/test_auth.py:15-57`; `tests/conftest.py:8-12`). Não copiar configuração de teste para produção.

Conta inativa e organização inativa bloqueiam autenticação/acesso conforme testes. Logout exige POST/CSRF. O admin técnico exige simultaneamente usuário ativo, staff, superuser e papel superadministrador (`accounts/admin_site.py:6-23`; `tests/test_auth.py:128-173`). Fluxo de recuperação/reset de senha, MFA e delegação entre organizações não foram encontrados; não presumir.

### Matriz de acesso observada (não exaustiva)

| Ator | Acesso confirmado no snapshot |
|---|---|
| Superadministrador | Gestão de organizações; não acessa rotas de negócio cobertas pelos testes (`accounts/views.py:60-82`; `tests/test_auth.py:102-125`). |
| Administrador | Gestão de usuários da própria organização e CRUD de cadastros (`accounts/views.py:103-165`; `cadastros/views.py:16-18`). |
| Solicitante | Cria pedidos e vê somente suas próprias solicitações (`liberacoes/views.py:28-41, 74-128`; `tests/test_isolamento.py:127-140`). |
| Analista | Fila de solicitações pendentes, decisão e revogação; consulta liberações (`liberacoes/views.py:92-128, 158-237`). |
| Gestor | Consulta detalhe de solicitação do tenant e lista de liberações conforme achados das views/testes; ações de decisão/revogação permanecem para analista (`liberacoes/views.py:131-185, 187-237`). |

A lista acima representa permissões explicitamente descritas nas auditorias, não uma matriz completa de todos os endpoints/métodos; endpoints não demonstrados devem ser inventariados e testados antes do aceite.

### Regras de isolamento

- Organização obrigatória para todos os papéis exceto superadministrador; este não pertence a tenant (`accounts/models.py:50-60`).
- Usuários de organização são listados/consultados no escopo do administrador e superadministradores ficam excluídos; criação injeta organização do lado servidor (`accounts/views.py:103-140`).
- Consultas de negócio filtram por organização; `None` produz queryset vazio. Objetos fora do tenant retornam 404 nos caminhos auditados (`accounts/models.py:87-109`; `accounts/permissions.py:46-56`).
- Formulários e serviços devem rejeitar referências cross-tenant; testes cobrem cadastro, solicitação, decisão, revogação, histórico e liberação (`tests/test_isolamento.py:64-139`; `tests/test_integridade.py:14-148`).
- Triggers PostgreSQL validam relações de tenant em registros dependentes (`liberacoes/migrations/0004_integridade_multiempresa.py:31-117`).

**Requisito arquitetural:** tenant não é filtro de interface; deve ser aplicado em cada serviço/repositório/query de backend, com organização obtida da identidade autenticada. O cliente React não escolhe livremente tenant de criação. Definir também se `organização_id` de registros persistidos é imutável ou precisa de fluxo de transferência com revalidação.

## 8. Modelo de dados e migrações PostgreSQL necessárias

O snapshot declara PostgreSQL exclusivo, credenciais por `POSTGRES_*` e usuário customizado (`config/settings.py:78-89`). As migrações-alvo, em ferramenta Java a escolher (Flyway/Liquibase ou equivalente), precisam reproduzir e testar pelo menos:

1. **Tabelas/relacionamentos:** as 11 entidades de domínio acima, FKs com comportamento equivalente a `PROTECT`, tenant obrigatório e nulidade organizacional somente para superadministrador. Tabelas nativas do Django não são requisito de implementação Java em si; reproduzir apenas capacidades necessárias de identidade/autorização decididas.
2. **Chaves e checks:** unicidade global de organização e username; unicidade organizacional de transportadora/nome, motorista/CPF, veículo/placa e regra/código; check de período de vínculo; checks de janela/estados; liberação 1:1; unicidade de avaliação por solicitação/regra. Evidências: `accounts/migrations/0001_initial.py:19-40, 41-195`; `cadastros/migrations/0001_initial.py:208-237`; `liberacoes/migrations/0001_initial.py:60-385`; `liberacoes/migrations/0003_avaliacaoregra_avaliacao_regra_unica_por_solicitacao_and_more.py:15-28`; `liberacoes/migrations/0005_liberacao_liberacao_estado_valido_and_more.py:16-43`.
3. **Triggers/funções SQL PostgreSQL:** último administrador ativo (`accounts/migrations/0002_ultimo_administrador.py:6-26`); histórico sem UPDATE/DELETE (`liberacoes/migrations/0002_historico_imutavel.py:5-25`); integridade cross-tenant (`liberacoes/migrations/0004_integridade_multiempresa.py:31-117`); liberação somente se solicitação aprovada (`liberacoes/migrations/0006_liberacao_exige_aprovacao.py:6-24`). Recriar e testar em PostgreSQL real de destino; validação de serviço/ORM sozinha não substitui as invariantes de banco requeridas.
4. **Índices:** timestamp do histórico tem índice explícito; índices usuais de FK/unique são gerados pelo ORM. Nenhum índice composto adicional foi encontrado (`liberacoes/models.py:216-268`; auditoria de schema). Definir índices novos com base em queries/planos medidos, não presumir que existam.
5. **Dados iniciais:** provisionar conscientemente regras iniciais por organização. A avaliação falha sem regra ativa e o seed/fixtures cria regras, mas a criação comum de organização não demonstrou provisionamento automático (`liberacoes/management/commands/seed_demo.py:123-124`; `liberacoes/regras.py:142-193`). Definir se novas organizações recebem R01–R05 automaticamente e como separar R05 demonstrativa.
6. **Transações e concorrência:** enviar/avaliar/decidir/revogar/expirar devem agrupar alterações, avaliação/liberação e eventos em transações; concorrência usa locks em fluxos auditados (`liberacoes/services.py:163-335`; auditoria de schema/serviços). Definir testes concorrentes explícitos para a tecnologia-alvo.

**Cuidado:** validators e `clean()` não equivalem a checks SQL. A auditoria indica que CPF/CNPJ/CNH/placa e várias coerências são validadas na aplicação, não integralmente no DDL (`cadastros/migrations/0001_initial.py:208-237`; `cadastros/validators.py:11-58`). Enumerar quais invariantes devem resistir também a escrita SQL direta. Triggers observados têm lacunas potenciais para alterações de organizações-pai; revisar imutabilidade de tenant e transferências antes de fechar o schema.

## 9. Matriz de testes de aceitação ligada à suíte atual

| Área/cenário de aceite | Critério observável | Testes atuais citados |
|---|---|---|
| Login, logout e proteção | Credenciais válidas/inválidas; conta/tenant inativo barrado; logout POST/CSRF; senha real hashada. | `tests/test_auth.py:15-58, 128-173` |
| Papéis e tenant | Matriz parcial de rotas; superadmin administra organizações, não negócio; objetos de outra organização não são vistos/modificados; solicitante só vê os próprios. | `tests/test_auth.py:60-125`; `tests/test_isolamento.py:14-62, 64-139` |
| Organização e usuários | Criação atômica com primeiro administrador; validação de senha; gestão de usuário; autoproteção; preservar último administrador também em update direto. | `tests/test_usuarios_organizacoes.py:12-98`; trigger `accounts/migrations/0002_ultimo_administrador.py:6-26` |
| Cadastro/documentos | Normalização e validação CPF/CNPJ/placa; unicidade organizacional de CPF; máscara; relação veículo/transportadora; vigência de vínculo; exclusão protegida. | `tests/test_cadastros.py:24-194` |
| Solicitação | Revisão não persiste; envio associa ator/tenant/registros; dados e relações inválidas não persistem; serviço e interface aplicam validações. | `tests/test_solicitacoes.py:19-162` |
| Avaliação automática | R01–R05 selecionados, precedência reprovar > análise manual > aprovar, regras ativas, sem regras, código desconhecido, idempotência/bloqueio de reavaliação e geração de liberação somente em aprovação. | `tests/test_avaliacao.py:34-230` |
| Decisão manual | Apenas pendente e analista; justificativa; janela encerrada impede aprovação mas não reprovação; ator/data; sem decisão duplicada; rollback em falha. | `tests/test_decisao.py:22-173` |
| Máquina de estados | Arestas válidas e inválidas, terminais e sem saltos de estado nos ciclos da solicitação e liberação. | `tests/test_estados.py:18-89` |
| Liberação | Aprovação cria liberação com janela correspondente; revogação justificada e autorizada; expiração idempotente; utilização única; não revogar expirada. | `tests/test_revogacao.py:21-155`; `tests/test_avaliacao.py:34-52` |
| Histórico e integridade DB | Ordem, conteúdo, ator/sistema; append-only via ORM e SQL; checks multiempresa e liberação requer solicitação aprovada. | `tests/test_historico.py:19-110`; `tests/test_integridade.py:14-149` |
| Jornadas web | Fluxo manual, automático aprovado e reprovado por HTTP, inclusive consulta do histórico e revogação. | `tests/test_fluxo_completo.py:90-210` |
| Seed | Repetição idempotente preserva organização, pedidos e hash e contém cenários/papéis esperados. | `tests/test_seed_demo.py:8-41` |

**Lacunas de aceitação que precisam ser decididas/testadas no alvo:** limites temporais exatos e fuso; resposta HTTP/mensagens em erros; reprovação manual e seus eventos; concorrência simultânea de decisão/revogação/uso; matriz completa método × rota × papel; política de uso antes de `valida_de`; todas as relações cross-tenant no banco. A cobertura atual não prova essas propriedades por ausência de asserts identificados nas auditorias.

## 10. Riscos, decisões e perguntas em aberto

### Riscos confirmados/derivados da evidência

- **Compatibilidade do framework:** as classes usadas do ZIP compilaram com JDK 21.0.13.1 e Servlet API 4.0.1; o controller APO2 respondeu HTTP 200 sob Tomcat 9.0.124. O app completo do exemplo não foi implantado e exige validações adicionais.
- **Banco incompatível por padrão:** o provisionador e `script.sql` do exemplo são MySQL. Um probe JDBC do perfil `pgsql` passou em PostgreSQL 16.15, mas não valida provisionamento, migrações, CRUD persistente, pool ou concorrência; portar e ensaiar migrações/DDL em banco limpo continua pendente.
- **SQL dinâmico:** PreparedStatement protege valores, não identificadores/JOIN/raw concatenados; só permitir identificadores e fragmentos internos por allowlist (`ProjetoExemplo.zip`, achados fornecidos).
- **Acesso indevido no exemplo:** não reutilizar `/api/consulta-direta` sem sessão, credenciais/pepper de demonstração nem CORS amplo (`ProjetoExemplo.zip`, achados fornecidos).
- **Concorrência/conexões:** mapa estático com uma Connection por perfil não é pool por requisição e pode conflitar com concorrência/ciclo de vida; selecionar pool real ou integração gerenciada e provar carga/transação (`ProjetoExemplo.zip`, achados fornecidos).
- **Regras fora do serviço:** checks de estado não codificam todas as transições; o fluxo normal usa serviços. Escritas diretas podem contornar regras não impostas no banco.
- **Triggers com escopo parcial:** evidência de triggers sobre tabelas dependentes, sem prova de proteção contra alteração posterior da organização dos pais; trigger de aprovação é em INSERT/UPDATE da liberação e não revalida mudança posterior de estado da solicitação. Tratar como risco a verificar, não como comportamento desejado.
- **Regras/seeds:** sem regras ativas a solicitação falha; provisionamento de novas organizações não está demonstrado. R05 é demonstrativa e código ativo desconhecido falha.
- **Tempo e utilização:** serviço observado expira por validade final, mas a auditoria aponta que não compara `valida_de` ao agora; definir explicitamente se uso antes do início é permitido. Não há job periódico demonstrado; sem execução do comando, expiração pode atrasar.
- **Testes e produção:** testes comuns substituem hash por MD5; somente teste `hash_real` prova PBKDF2. Compose é ambiente local com DEBUG/runserver e credenciais hard-coded; não usar como blueprint produtivo.
- **Evidência incompleta do framework:** README/MANUAL divergem do ZIP em itens de arquivo, caminhos, servlet e drivers. Compilação, 65 asserts não relacionados a banco, rota HTTP APO2 e probe JDBC PostgreSQL mínimo passaram; os testes que provisionam/modificam MySQL foram omitidos. Migrações, pool/concorrência, integração React e autorização multiempresa ainda não foram demonstrados.

### Decisões a registrar antes de fechar o desenho

1. Identificador de login: preservar username ou exigir e-mail? Somente username foi demonstrado.
2. Papel permitido: adicionar check enum no banco além de consistência papel–organização? O check explícito auditado relaciona papel e nulidade da organização.
3. Último administrador: estratégia de lock/constraint/trigger em Java + PostgreSQL e regras para transferência de organização.
4. Ajudante: entidade nova, sinônimo de motorista ou fora do TCC?
5. CNPJ único? Vínculos sobrepostos/duplicados? CNH com validade passada é permitido no cadastro?
6. Regras: provisionamento automático por organização; R05 demonstrativa ativa em produção ou substituída; gestão/versionamento de regra.
7. Datas: fuso, inclusividade do fim, semântica de janela e CNH; permitir utilização antes de `valida_de`? Quem/qual sistema pode usar e qual identidade fica no evento?
8. Expiração: executor, frequência/SLA e comportamento de telas que acionam expiração sob demanda.
9. API: mecanismo de sessão/token, CSRF/CORS, códigos e contratos de erro, e matriz total de endpoints.
10. Framework: qual commit/tag do ZIP é baseline; versão Java, Servlet API/container e configuração PostgreSQL suportadas; testes de compilação e smoke test mínimos.
11. Integridade: política de imutabilidade de `organizacao_id` e garantias contra alteração direta; adoção de FKs compostas/triggers ou alternativa equivalente.
12. Requisitos e UX do TCC que não constam no snapshot devem ser validados com orientador/dono do produto; esta matriz não preenche lacunas por suposição.

## 11. Limitações e alertas do ZTF_J2EE; mitigação proposta

| Achado no ZIP | Consequência | Mitigação antes de adotar |
|---|---|---|
| Servlet/JSP com `javax.servlet`; README sugere `javac --release 21` e Tomcat 9. | Compilação reproduzida e rota health verificada em Tomcat 9.0.124 com Servlet 4.0. | Manter o runtime `javax.servlet` sem conversão implícita para Jakarta; ampliar testes antes de implantar o app completo. |
| ACL em `routes.json`, Router → Controller/Action, `JsonResponse`, `RequestHelper`. | Uma rota pública de health retornou JSON HTTP 200; isso não valida sessão, papéis nem CORS de negócio. | Testar rotas autenticadas/negadas e contratos de erro quando a autenticação/API forem implementadas; manter autorização no servidor. |
| `DBQuery` parametriza valores mas concatena nomes de tabela/campo/ordenação/JOIN/raw. | Risco de SQL injection por estrutura se entrada externa puder controlar fragmentos. | Allowlist fechada interna por operação; nenhum identificador SQL vindo do request; teste negativo de injeção e revisão de cada chamada. |
| Provisionador e `script.sql` efetivamente MySQL; perfil pgsql não prova provisionamento. | Não atende o requisito PostgreSQL sem portabilidade/testes; diferenças em `AUTO_INCREMENT`, `ENUM`, `INSERT IGNORE`, `USE`, collation/engine. | Criar migrações PostgreSQL nativas e executar do zero em PostgreSQL compatível; testar constraints e triggers em CI. |
| `/api/consulta-direta` sem sessão lê `usuarios`; exemplos com credenciais/pepper demonstrativos e CORS amplo. | Exposição de dados e configuração insegura se copiados. | Remover/fechar a rota, rotacionar segredos, externalizar secrets e definir CORS mínimo; teste de autorização por tenant. |
| `DBConnection` compartilha uma conexão estática por perfil, sem pool real por requisição. | Risco de race, transação compartilhada e esgotamento/estado inconsistente. | Substituir por pool ou datasource comprovado, definir aquisição/liberação por operação, isolamento transacional e testes concorrentes. |
| README/MANUAL não coincidem integralmente com conteúdo do ZIP. | Instruções podem não reproduzir build/implantação. | Auditoria do código extraído, inventário de dependências e smoke test documentado; tratar documento como orientação, não contrato. |

As descrições acima são os achados do ZIP fornecidos; como as auditorias não forneceram caminhos/linhas internos para o framework, não se atribuem referências de linha fictícias. Compilação, prova HTTP e probe JDBC transacional mínimo estão registradas em `docs/validacao-framework.md`; compatibilidade funcional não deve ser prometida até demonstrar migrações, CRUD persistente, pool/concorrência e completar os testes de negócio.

## 12. Sequência técnica de fases: primeira integração executável e commits pequenos

Sequência ampla originalmente proposta em 2026-12-02. Ela foi supersedida pelo recorte acadêmico mínimo de [`docs/escopo-academico.md`](escopo-academico.md), publicado em 2026-12-05; os passos abaixo permanecem somente como registro da proposta inicial, não como escopo vigente:

1. **Baseline reproduzível — concluído.** Código compilado sem alterações com JDK 21.0.13.1 + Servlet API 4.0.1; 65 asserts sem banco passaram. Os testes de DB que provisionam/modificam MySQL não foram executados.
2. **Prova HTTP mínima — concluída.** Um controller APO2 que herda de `controllers.Controller` usa Router e `JsonResponse`; Tomcat 9.0.124 respondeu HTTP 200 em `/api/health`, e a rota SQL de demonstração `/api/consulta-direta` respondeu 404. Isso não valida sessão nem PostgreSQL.
3. **Probe JDBC/PostgreSQL — concluído.** `DBConnection.getStaticConnection()` conectou via perfil `pgsql` a PostgreSQL 16.15; prepared statements, leitura e rollback de tabela temporária passaram. Nenhum schema persistente foi criado; pool, concorrência e migração versionada continuam pendentes.
4. **API React ponta a ponta mínima.** Uma tela React consome endpoint de leitura controlado, com CORS limitado e erro explícito; autenticação/tenant ainda não simulados como segurança de produção. Commit de UI e API claramente delimitado.
5. **Identidade e tenant.** Implementar usuário/papéis, login/logout/CSRF ou mecanismo API decidido, organização, consulta por tenant e teste de 404 cross-tenant. Não avançar CRUD antes de prova de isolamento no backend e DB.
6. **Cadastros essenciais.** Migrar organizações/usuários conforme ordem, depois transportadora/motorista/veículo/vínculo; validar normalização, unicidade e integridade. Commits por entidade/constraint, com migrações pequenas e reversíveis quando possível.
7. **Solicitação e estados sem automação.** Criar fluxo de revisão sem persistência e submissão; centralizar transições no serviço; transações e eventos desde o primeiro fluxo persistente.
8. **Regras e avaliação.** Implementar R01–R05 explicitamente, precedência, avaliações e seed idempotente; testes unitários e de integração para ausência/código desconhecido de regra; resolver política de R05.
9. **Decisão, liberação, revogação, expiração e uso.** Um caso de uso por incremento, com locks/atomicidade e evento; decidir execução periódica e identidade do uso antes de expor rota.
10. **Hardening e aceite.** Triggers/checks PostgreSQL, matriz completa de rotas/papéis, testes cross-tenant/concorrentes, revisão de segredos/CORS/SQL, testes de jornadas React e documentação de operação. Só declarar compatibilidade funcional após evidências.

Em cada fase: um commit pequeno por intenção, migração e teste juntos; não misturar refatoração do framework, mudança de schema e nova funcionalidade no mesmo commit. Build, rota HTTP e probe JDBC transacional mínimo estão validados; antes de persistir regras/dados do domínio, falta definir estratégia de conexão e migrações versionadas e validar schema/CRUD em PostgreSQL isolado.

## 13. Declaração final de estado

Este relatório descreve a auditoria estática inicial do snapshot Django e uma proposta ampla de reconstrução. Ele é histórico, não descreve o estado atual do APO2 e não define os requisitos vigentes. Desde a auditoria, o APO2 implementou persistência PostgreSQL, autenticação com sessão, autorização por perfil, CRUD de motoristas, anexos protegidos, solicitações e interface JSP com jQuery AJAX. As versões e evidências executadas estão em [`docs/escopo-academico.md`](escopo-academico.md) e [`docs/validacao-framework.md`](validacao-framework.md). O recorte não implementa todos os módulos ou regras do TCC e não declara equivalência funcional.
