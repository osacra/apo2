# Casos de uso do APO2

As especificações abaixo descrevem a API e as telas JSP existentes em 2026-12-12. A autorização é feita no servidor por sessão HTTP e perfil. O código de rotas em `backend/src/main/webapp/WEB-INF/etc/routes.json` é a referência operacional.

## Atores

- **Visitante:** não possui sessão autenticada.
- **Usuário:** conta autenticada com perfil `USUARIO`.
- **Admin:** conta autenticada com perfil `ADMIN`.
- **PostgreSQL e armazenamento privado:** recursos externos usados pelos casos de domínio.

Admin tem acesso às leituras comuns permitidas à conta autenticada, além das operações administrativas. No contrato atual, tanto Admin quanto Usuário podem criar solicitações pela API, embora o formulário de criação esteja na tela Usuário.

## UC-01 — Autenticar

**Atores:** Visitante.
**Pré-condições:** aplicação disponível e conta cadastrada no PostgreSQL.
**Fluxo principal:** (1) Visitante informa e-mail e senha em `/login`. (2) A tela envia JSON para `POST /api/auth/login` via AJAX. (3) O serviço normaliza o e-mail, consulta a conta e verifica a senha PBKDF2 e o estado ativo. (4) O controller invalida a sessão anterior, cria/rotaciona `JSESSIONID` e configura 30 minutos de inatividade. (5) A resposta `200` inclui usuário público e redirecionamento conforme perfil.
**Pós-condições:** sessão contém identidade e perfil; o hash da senha não é devolvido ao cliente.
**Alternativos e exceções:** JSON inválido ou e-mail/senha malformados geram `400`; credencial incorreta ou conta inativa gera `401`; falha interna no banco gera `500`. Nenhuma sessão autenticada é criada nos fluxos de falha.

## UC-02 — Encerrar sessão

**Atores:** Usuário ou Admin.
**Pré-condições:** sessão existente.
**Fluxo principal:** (1) A tela envia `POST /api/auth/logout`. (2) O controller invalida a sessão corrente. (3) A API responde `200` com envelope JSON de sucesso.
**Pós-condições:** o identificador de sessão deixa de autenticar novas requisições.
**Alternativos e exceções:** a tentativa de logout sem sessão é bloqueada pela configuração da rota e retorna `401`.

## UC-03 — Consultar motoristas

**Atores:** Usuário ou Admin.
**Pré-condições:** sessão autenticada.
**Fluxo principal:** (1) A tela solicita `GET /api/motoristas`. (2) O controller consulta o serviço e o repository. (3) A API retorna `200` e a lista JSON com id, nome e CPF.
**Pós-condições:** nenhuma alteração persistente.
**Alternativos e exceções:** sessão ausente/inválida resulta em `401`; erro de banco resulta em `500`.

## UC-04 — Cadastrar motorista

**Atores:** Admin.
**Pré-condições:** sessão Admin válida; nome e CPF preenchidos.
**Fluxo principal:** (1) Admin envia `POST /api/motoristas` com JSON. (2) A API exige perfil Admin. (3) O serviço limpa e valida nome e CPF. (4) O repository grava o motorista com `PreparedStatement`. (5) A API responde `201` com o registro criado.
**Pós-condições:** motorista persistido com CPF de 11 dígitos normalizado.
**Alternativos e exceções:** payload ou campos inválidos retornam `400`; CPF duplicado retorna `409`; visitante recebe `401`; Usuário recebe `403`; falha não tratada de banco retorna `500`.

## UC-05 — Editar motorista

**Atores:** Admin.
**Pré-condições:** sessão Admin válida e motorista existente.
**Fluxo principal:** (1) Admin envia `PUT /api/motoristas/{id}` com nome e CPF. (2) A API autoriza o perfil. (3) O serviço valida id, nome e CPF. (4) O repository atualiza a linha. (5) A API responde `200` com os valores persistidos.
**Pós-condições:** dados do motorista atualizados.
**Alternativos e exceções:** id/dados inválidos retornam `400`; motorista ausente retorna `404`; CPF duplicado retorna `409`; visitante recebe `401`; Usuário recebe `403`; falha de banco retorna `500`.

## UC-06 — Excluir motorista

**Atores:** Admin.
**Pré-condições:** sessão Admin válida e id do motorista informado.
**Fluxo principal:** (1) Admin envia `DELETE /api/motoristas/{id}`. (2) A API exige perfil Admin. (3) O repository tenta excluir a linha. (4) A API responde `200`.
**Pós-condições:** motorista removido do banco.
**Alternativos e exceções:** id inválido retorna `400`; inexistente retorna `404`; constraint de solicitação ou arquivo retorna `409`; visitante recebe `401`; Usuário recebe `403`; erro inesperado retorna `500`.

## UC-07 — Enviar anexo de motorista

**Atores:** Admin; PostgreSQL e diretório privado.
**Pré-condições:** sessão Admin válida; motorista existente; arquivo selecionado; `APO2_UPLOAD_DIR` gravável e fora do webapp.
**Fluxo principal:** (1) Admin seleciona arquivo na tela. (2) jQuery envia `FormData` com `motoristaId` e `arquivo` para `POST /api/arquivos`. (3) O controller verifica perfil Admin. (4) O serviço confere tamanho e assinatura do conteúdo, detecta MIME, valida o motorista, gera UUID, grava arquivo temporário e move para armazenamento privado. (5) O repository registra metadados e SHA-256 no PostgreSQL. (6) A API responde `201` com metadados e URL de download autenticada.
**Pós-condições:** bytes fora da área pública do WAR e metadados associados ao motorista; nenhum caminho físico é enviado ao browser.
**Alternativos e exceções:** ausência de sessão retorna `401`; Usuário recebe `403`; arquivo inválido retorna `400`; motorista ausente retorna `404`; arquivo acima de 10 MiB ou requisição multipart acima do limite retorna `413`; falha ao gravar metadados limpa o arquivo recém-gravado e retorna `500`.

## UC-08 — Consultar anexos de motorista

**Atores:** Usuário ou Admin.
**Pré-condições:** sessão autenticada e motorista existente.
**Fluxo principal:** (1) A tela solicita `GET /api/arquivos?motoristaId={id}`. (2) O serviço consulta os metadados. (3) A API responde `200` com nome, MIME, tamanho, data e link autenticado de download.
**Pós-condições:** nenhuma alteração persistente.
**Alternativos e exceções:** id inválido retorna `400`; motorista inexistente retorna `404`; sessão ausente retorna `401`; falha de banco retorna `500`.
**Política vigente:** qualquer conta autenticada pode consultar anexos de qualquer motorista; não há filtro por propriedade do pedido. Upload, porém, é Admin-only.

## UC-09 — Baixar anexo

**Atores:** Usuário ou Admin; armazenamento privado.
**Pré-condições:** sessão autenticada, metadados e bytes existentes no armazenamento.
**Fluxo principal:** (1) Browser solicita `GET /api/arquivos/{id}` usando o cookie de sessão. (2) Controller exige sessão. (3) O serviço resolve a chave UUID dentro do diretório configurado e verifica que o caminho está fora do webapp. (4) O controller devolve bytes com MIME validado, `Content-Disposition`, `nosniff` e cabeçalhos sem cache.
**Pós-condições:** arquivo entregue somente pela rota autenticada; nenhum estado de domínio é alterado.
**Alternativos e exceções:** id inválido retorna `400`; anexo/metadados ou bytes ausentes retorna `404`; visitante retorna `401`; falha interna na consulta retorna `500`. Não há checagem de vínculo entre sessão e motorista/solicitação.

## UC-10 — Criar solicitação de liberação

**Atores:** Usuário ou Admin; PostgreSQL.
**Pré-condições:** sessão autenticada; motorista existente; finalidade com 3–2000 caracteres.
**Fluxo principal:** (1) Usuário preenche motorista e finalidade na tela. (2) AJAX envia JSON para `POST /api/solicitacoes-liberacao`. (3) O controller obtém `usuarioId` da sessão, sem confiar em identidade enviada pelo browser. (4) O serviço valida os dados. (5) O repository grava a solicitação em estado `SOLICITADA`, associada ao motorista e usuário. (6) A API responde `201` com dados da solicitação.
**Pós-condições:** pedido armazenado com proprietário obtido no servidor e status inicial `SOLICITADA`.
**Alternativos e exceções:** sessão ausente retorna `401`; dados inválidos retornam `400`; motorista ausente retorna `404`; falha de banco retorna `500`. A aplicação não avalia nem aprova a solicitação.

## UC-11 — Consultar solicitações

**Atores:** Usuário ou Admin.
**Pré-condições:** sessão autenticada.
**Fluxo principal:** (1) Cliente envia `GET /api/solicitacoes-liberacao`. (2) O serviço aplica escopo: todas as solicitações para Admin e somente as próprias para Usuário. (3) A API responde `200` com JSON.
**Pós-condições:** nenhuma alteração persistente.
**Alternativo — detalhe:** `GET /api/solicitacoes-liberacao/{id}` permite que Admin consulte qualquer pedido; Usuário consulta apenas um pedido próprio.
**Exceções:** sem sessão retorna `401`; id inválido retorna `400`; pedido inexistente ou de outro usuário retorna `404`; falha no banco retorna `500`.

## UC-12 — Bloquear operação administrativa

**Atores:** Usuário e Visitante.
**Pré-condições:** chamada direta a `POST/PUT/DELETE /api/motoristas` ou `POST /api/arquivos`.
**Fluxo principal:** (1) Cliente tenta operação administrativa sem usar a tela correspondente ou altera manualmente a requisição. (2) A API verifica a sessão e o perfil no servidor antes de executar o serviço. (3) Usuário recebe `403`; Visitante recebe `401`.
**Pós-condições:** nenhuma operação de domínio é executada e nenhum registro é alterado.
**Alternativos e exceções:** chamadas autorizadas por Admin seguem os fluxos UC-04–UC-07. O simples bloqueio do botão na tela não é a barreira de segurança.

## UC-13 — Consultar saúde técnica

**Atores:** Visitante ou operador.
**Pré-condições:** aplicação iniciada.
**Fluxo principal:** cliente chama `GET /api/health`; o controller responde status JSON de saúde sem exigir sessão.
**Pós-condições:** nenhuma alteração.
**Exceções:** indisponibilidade do processo/container impede a resposta.
