# APO2 — Reconstrução do TCC

Reconstrução do sistema do repositório [`osacra/tcc`](https://github.com/osacra/tcc), migrando o backend Django/Python para Java e a interface para React, com PostgreSQL e uso do framework Java fornecido pelo professor (ZTF_J2EE).

## Estado atual

- **Fase:** prova de integração HTTP mínima concluída.
- **Implementação do TCC:** os módulos de domínio ainda não foram migrados.
- **Endpoint disponível:** `GET /api/health`, implementado sobre `controllers.Controller`, `JsonResponse` e o Router declarativo do ZTF_J2EE.
- **Validação:** compilação do framework, 65 verificações não relacionadas a banco e smoke test em Tomcat 9.0.124 aprovados.
- **Segurança desta etapa:** o WAR usa somente a rota APO2 de health; a rota SQL demonstrativa sem sessão responde 404.
- **Fonte do TCC analisada:** `osacra/tcc`, branch `main`, commit `8991a9e32fcf5bac4a066054f0ef33013063820b`.
- **Banco-alvo:** PostgreSQL, ainda não conectado nem validado. O smoke test usa perfil `pgsql` apenas para impedir o provisionamento MySQL do exemplo; não executa JDBC.

## Documentação

- [Análise inicial do TCC, regras, entidades, riscos e matriz de testes](docs/analise-inicial-tcc.md)
- [Validação compilada e smoke test do framework](docs/validacao-framework.md)
- [Como compilar e testar o backend Java](backend/README.md)

## Escopo funcional observado

O TCC atual cobre contas e organizações, papéis, transportadoras, motoristas, veículos, vínculos motorista–transportadora, solicitações de liberação, avaliação automática, decisão manual, revogação/expiração/utilização e histórico de eventos. A auditoria não encontrou entidade de ajudante no snapshot; confirmar o requisito antes de implementá-la.

## Próximos marcos

1. Validar uma conexão JDBC e migração mínima em PostgreSQL isolado.
2. Demonstrar a comunicação React/Axios → API Java.
3. Implementar identidade, autorização e isolamento por organização antes dos cadastros e fluxos de negócio.

O endpoint de saúde comprova apenas o fluxo Tomcat → Servlet → Router → resposta JSON. Não comprova PostgreSQL, autenticação, isolamento multiempresa ou equivalência funcional com o TCC.
