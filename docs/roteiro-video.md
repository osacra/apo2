# Roteiro de vídeo demonstrativo — APO2

**Duração planejada:** 8 minutos e 20 segundos. O link será preenchido somente depois da gravação.
**Preparação:** iniciar PostgreSQL e Tomcat com o WAR construído; importar seeds; conferir que `APO2_UPLOAD_DIR` está fora do webapp; deixar um PDF sintético válido de até 10 MiB disponível. Usar apenas dados demonstrativos.

| Tempo | Demonstração | O que dizer ou destacar |
|---|---|---|
| 0:00–0:35 | Abertura e recorte | Apresentar APO2 como recorte acadêmico de motoristas, anexos e solicitações. Explicar que o projeto não implementa regras de aprovação/liberação do TCC completo. |
| 0:35–1:25 | Arquitetura e diagramas | Mostrar `README.md`, diagrama de casos de uso e diagrama de classes. Nomear Java 21, ZTF_J2EE, Tomcat 9, PostgreSQL, JSP, Bootstrap 5 e jQuery AJAX. Explicar que React/Vite é referência e que o WAR serve JSP. |
| 1:25–2:05 | Login Admin | Entrar com a conta seed `admin@apo2.local` e sua senha demonstrativa. Mostrar redirecionamento à área Admin e a sessão criada. Não mostrar segredos reais de ambiente. |
| 2:05–3:25 | CRUD de motoristas | Consultar a lista, cadastrar motorista de demonstração, editar o registro e excluir um registro não referenciado. Explicar que exclusão com solicitações/anexos associados retorna `409`. |
| 3:25–4:20 | Upload e consulta | Selecionar o motorista de demonstração, enviar o PDF sintético, mostrar metadados na lista e baixar pelo endpoint autenticado. Explicar que bytes ficam fora do webapp; não mostrar caminho físico. |
| 4:20–4:45 | Sair da conta Admin | Acionar logout e confirmar a volta à tela de login. |
| 4:45–5:25 | Login Usuário | Entrar com `usuario@apo2.local` e a senha demonstrativa correspondente. Mostrar que a tela Usuário permite consultar motoristas e solicitações próprias. |
| 5:25–6:15 | Criar e consultar solicitação | Selecionar motorista, preencher finalidade, enviar e localizar a solicitação na lista. Destacar status `SOLICITADA` e que não há aprovação implementada. |
| 6:15–6:55 | Bloqueio administrativo | Com sessão Usuário, tentar operação administrativa por requisição direta em ambiente de demonstração, como `POST /api/motoristas` ou upload. Mostrar HTTP `403` e que nenhum dado foi alterado. Uma tentativa anônima, se mostrada, deve retornar `401`. |
| 6:55–7:45 | AJAX, JSON e Network | Abrir DevTools → Network. Repetir uma consulta ou criação. Mostrar método, rota, status HTTP e envelope JSON (`status`, `message`, `data`). No upload, destacar `multipart/form-data` com boundary automático e o uso de `FormData`. Não definir manualmente o header multipart. |
| 7:45–8:20 | Testes e encerramento | Mostrar o comando `backend/scripts/smoke-domain.sh` e os testes Vitest da referência React, distinguindo-os. Citar limite de 10 MiB e a limitação de que qualquer conta autenticada pode baixar anexos de qualquer motorista. Encerrar sem afirmar testes não executados durante a gravação. |

## Checklist de gravação

Antes de gravar, confirme que PostgreSQL, Tomcat e o WAR respondem; que as contas seed funcionam; que há registros demonstrativos; e que o arquivo selecionado é sintético, permitido e menor que 10 MiB. Não exponha `PGPASSWORD`, dados pessoais, tokens ou caminhos locais sensíveis. Use DevTools para evidenciar respostas reais, sem editar ou simular o conteúdo da aba Network.

**Link do vídeo:** `[PREENCHER APÓS A GRAVAÇÃO]`
