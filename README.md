# APO2 — Reconstrução do TCC

Reconstrução do sistema do repositório [`osacra/tcc`](https://github.com/osacra/tcc), migrando o backend Django/Python para Java e a interface para React, com PostgreSQL e uso do framework Java fornecido pelo professor (ZTF_J2EE), sujeito à prova de compatibilidade.

## Estado atual

- **Fase:** análise de requisitos e arquitetura inicial.
- **Implementação:** ainda não iniciada.
- **Fonte do TCC analisada:** `osacra/tcc`, branch `main`, commit `8991a9e32fcf5bac4a066054f0ef33013063820b`.
- **Framework de referência:** ZIP `ProjetoExemplo.zip` (ZTF_J2EE), contendo código, README e manual.
- **Banco-alvo:** PostgreSQL. O exemplo do framework tem provisionamento e script de schema orientados a MySQL; a compatibilidade precisa ser demonstrada antes da adoção.

## Documentação

- [Análise inicial do TCC, regras, entidades, riscos e matriz de testes](docs/analise-inicial-tcc.md)

## Escopo funcional observado

O TCC atual cobre contas e organizações, papéis, transportadoras, motoristas, veículos, vínculos motorista–transportadora, solicitações de liberação, avaliação automática, decisão manual, revogação/expiração/utilização e histórico de eventos. A auditoria não encontrou entidade de ajudante no snapshot; confirmar o requisito antes de implementá-la.

## Próximos marcos

1. Revisar decisões em aberto do relatório, incluindo o requisito de ajudante e o provisionamento das regras por organização.
2. Fixar a versão de Java/Servlet/container e compilar o framework original sem alterações.
3. Demonstrar uma rota JSON mínima e conexão transacional real ao PostgreSQL.
4. Só então iniciar os módulos com migrações, testes e commits pequenos por funcionalidade.

Não há, neste momento, comandos de execução da aplicação reconstruída, pois o código ainda não foi criado nem validado.
