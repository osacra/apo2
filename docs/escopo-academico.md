# Escopo e estado atual do APO2

**Atualização:** 2026-12-12
**Repositório:** [`osacra/apo2`](https://github.com/osacra/apo2)

## Objetivo e limite do recorte

O APO2 é uma aplicação acadêmica demonstrável para evidenciar integração entre Java, o framework ZTF_J2EE fornecido pelo professor, Tomcat 9, PostgreSQL, sessões HTTP, autorização por perfil, interface JSP e chamadas AJAX/JSON. O tema deriva do TCC em [`osacra/tcc`](https://github.com/osacra/tcc), mas o APO2 não reconstrói nem declara equivalência funcional com o sistema Django completo. O repositório do TCC não foi alterado.

O recorte implementa cadastro de motoristas, anexos e solicitações de liberação. A solicitação permanece no estado inicial `SOLICITADA`; não há avaliação automática/manual, emissão de liberação ou decisão de aprovação.

## Arquitetura implantada

- **Backend:** Java 21, `javax.servlet`, Router/Controller do ZTF_J2EE, camadas `controllers`, `service`, `repository` e `model`.
- **Container:** Apache Tomcat 9. O WAR é implantado no contexto `/apo2`.
- **Interface final:** JSP sob `WEB-INF/views`, Bootstrap 5 e jQuery. Admin e Usuário chamam APIs por AJAX; anexos são enviados com `FormData`.
- **Referência:** React/Vite permanece em `frontend/` e seus sete testes Vitest continuam disponíveis. A saída Vite é validada no build, mas não substitui nem concorre com as telas JSP implantadas.
- **Persistência:** PostgreSQL via JDBC, `PreparedStatement`, conexões independentes por operação e `try-with-resources`.
- **Dependências empacotadas no WAR:** somente Gson e driver JDBC PostgreSQL. O ZTF é obtido separadamente por `ZTF_FRAMEWORK_HOME`; o framework e o WAR gerado não são parte do ZIP fonte por pendência de autorização de redistribuição.

## Funcionalidades e autorização

| Ator | Operações permitidas |
|---|---|
| Visitante | Consultar `/api/health` e carregar `/login`. APIs de domínio exigem sessão. |
| Admin | CRUD de motoristas; upload de anexos; leitura de motoristas, anexos e todas as solicitações. |
| Usuário | Leitura de motoristas e anexos; criar e consultar somente as próprias solicitações; baixar anexos por rota autenticada. |

As verificações de papel também são aplicadas no servidor. POST/PUT/DELETE de motoristas e upload exigem Admin. Listagem de solicitações filtra pelo usuário autenticado; uma consulta por ID de solicitação alheia responde `404`. O `userId` enviado pelo cliente não define o proprietário.

A API permite que Admin ou Usuário criem solicitações; a tela de Usuário oferece o formulário de criação. Qualquer usuário autenticado pode listar e baixar anexos de qualquer motorista. Não existe autorização de arquivo por solicitante ou motorista, nem endpoint de substituição/exclusão de anexos. Essa política deve ser confirmada antes de usar documentos sensíveis.

## Autenticação e sessões

O login usa e-mail, conta ativa e senha PBKDF2-HMAC-SHA256 com salt individual, 210.000 iterações e chave derivada de 256 bits. No login, a sessão anterior é invalidada, o `JSESSIONID` é rotacionado e o timeout por inatividade é de 30 minutos. Logout invalida a sessão.

Perfil e estado ativo são copiados para a sessão no login. O servidor não consulta novamente a conta a cada requisição. Uma alteração posterior de perfil ou estado não revoga imediatamente sessões já abertas; o efeito ocorre em novo login, logout ou expiração da sessão. Essa limitação deve ser considerada ao administrar contas.

## Persistência e dados reproduzíveis

`database/banco.sql` é o script completo para uma base vazia. Cria a tabela de controle de migrations, motoristas, usuários, solicitações e anexos, com chaves, constraints e índices. Insere Admin e Usuário demonstrativos, cinco motoristas e cinco solicitações.

As migrations versionadas V1 e V2 estão em `backend/db/migrations/`; `backend/scripts/migrate-postgres.sh` registra versões aplicadas em `apo2_schema_migrations`. O backend não migra o banco automaticamente. As credenciais seed e instruções de execução estão no [README principal](../README.md).

Anexos PDF/JPEG/PNG têm limite de 10 MiB. São gravados fora da pasta pública do WAR com nome interno UUID. O banco guarda o nome original, MIME detectado, tamanho, SHA-256 e identificador. URL estática direta não serve o arquivo; download exige sessão.

## Contrato HTTP

As APIs JSON usam o envelope `status`, `message` e `data`, com `status` igual a `success` ou `error`. Downloads retornam bytes do arquivo.

| Área | Códigos HTTP cobertos |
|---|---|
| Autenticação | `200` sucesso/logout, `400` payload inválido, `401` credencial ou sessão inválida. |
| Motoristas | `200` consulta/atualização/exclusão, `201` criação, `400` validação, `401` anônimo, `403` perfil Usuário em operação Admin, `404` ausente, `409` CPF duplicado ou exclusão com dependência. |
| Solicitações | `200` consulta/lista, `201` criação, `400` dados inválidos, `401` anônimo, `404` inexistente ou pertencente a outro usuário. |
| Anexos | `200` lista/download, `201` upload, `400` MIME/conteúdo inválido, `401` anônimo, `403` upload de Usuário, `404` ausente, `413` acima de 10 MiB. |

CPF é validado por formato de 11 dígitos; não há validação de dígitos verificadores.

## Evidências executadas

A validação completa mais recente foi executada em ambiente temporário com JDK 21, PostgreSQL 16.15, Tomcat 9.0.125 e Chromium:

- V1/V2 aplicadas e reaplicadas sem reaplicar versões registradas.
- Build WAR: 50 classes Java; somente `gson-2.10.1.jar` e `postgresql-42.7.4.jar` incluídos.
- Testes Java: conexão JDBC, `PreparedStatement`, rollback, autenticação PostgreSQL, CRUD, isolamento de solicitações, FK e validação.
- `smoke-auth.sh`: payload de login inválido, `/api/auth/me`, conta inativa, rotação e invalidação de `JSESSIONID`, ACL Admin/Usuário e logout.
- `smoke-domain.sh`: JSP/assets, envelope JSON/status, CRUD por HTTP e UI, operações proibidas, solicitações próprias, isolamento entre usuários, upload via `FormData`, MIME rejeitado, download autenticado e tamanho acima de 10 MiB rejeitado com `413`.
- Chromium carregou `admin.js` e `usuario.js` reais. Admin criou/editou/excluiu motorista e enviou/baixou anexo; Usuário criou e consultou solicitação.
- Vitest: 2 arquivos e 7 testes aprovados para a referência React.

Os dados de teste são sintéticos e o script remove registros temporários. As evidências não constituem teste de produção nem aprovação acadêmica do orientador.

## Limites conhecidos

- Não há organizações/tenant, transportadoras, veículos, CNH ou vínculo motorista–transportadora.
- Não há regras R01–R05, decisão manual, histórico completo, emissão, expiração, revogação ou uso de liberações.
- Não há revalidação do estado/perfil da conta em cada requisição, token CSRF explícito, MFA nem limitação de tentativas de login.
- A leitura de anexos não é isolada por usuário; qualquer conta autenticada pode baixar todos os documentos.
- As contas seed têm senhas conhecidas e servem apenas para demonstração local.
- O ZTF_J2EE não veio acompanhado de licença de redistribuição. É necessária autorização do professor/titular para incluir framework ou WAR em entrega que os redistribua.

## Integrantes e entrega acadêmica

Nomes, prontuários e tarefas não foram informados. Preencha somente após confirmação pela equipe; não deduza os dados a partir dos commits.

| Integrante | Prontuário | Tarefas |
|---|---|---|
| `[PREENCHER]` | `[PREENCHER]` | `[PREENCHER]` |

O roteiro do vídeo está em [`roteiro-video.md`](roteiro-video.md). O link de gravação permanece pendente.
