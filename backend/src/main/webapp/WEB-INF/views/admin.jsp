<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<!doctype html>
<html lang="pt-BR">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Painel administrativo — APO2</title>
  <link rel="stylesheet" href="${pageContext.request.contextPath}/assets/vendor/bootstrap.min.css">
  <link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/apo2.css">
</head>
<body>
  <div id="adminApp" data-context-path="${pageContext.request.contextPath}">
    <nav class="navbar navbar-expand-lg navbar-dark app-navbar">
      <div class="container-xl">
        <a class="navbar-brand fw-semibold" href="${pageContext.request.contextPath}/admin"><span class="brand-mark me-2">A</span>APO2</a>
        <div class="d-flex align-items-center gap-3 ms-auto">
          <span id="adminUser" class="navbar-text"></span>
          <button id="logoutButton" class="btn btn-outline-light btn-sm" type="button">Sair</button>
        </div>
      </div>
    </nav>
    <main class="container-xl py-4 py-lg-5">
      <header class="page-heading mb-4">
        <p class="eyebrow mb-2">Área administrativa</p>
        <h1 class="h2 mb-2">Motoristas</h1>
        <p class="text-secondary mb-0">Cadastre, edite e remova registros. Anexos são armazenados fora da área pública.</p>
      </header>
      <div id="adminFeedback" class="alert d-none" role="status"></div>
      <div class="row g-4 align-items-start">
        <section class="col-12 col-xl-8" aria-labelledby="driversTitle">
          <div class="card border-0 shadow-sm">
            <div class="card-header bg-white d-flex justify-content-between align-items-center py-3">
              <h2 id="driversTitle" class="h5 mb-0">Cadastro de motoristas</h2>
              <button id="refreshDrivers" type="button" class="btn btn-outline-primary btn-sm">Atualizar</button>
            </div>
            <div class="table-responsive">
              <table class="table align-middle mb-0">
                <thead><tr><th>Nome</th><th>CPF</th><th class="text-end">Ações</th></tr></thead>
                <tbody id="driverTableBody"><tr><td colspan="3" class="text-secondary p-4">Carregando...</td></tr></tbody>
              </table>
            </div>
          </div>
        </section>
        <section class="col-12 col-xl-4" aria-labelledby="driverFormTitle">
          <div class="card border-0 shadow-sm">
            <div class="card-body p-4">
              <h2 id="driverFormTitle" class="h5 mb-3">Cadastrar motorista</h2>
              <form id="driverForm">
                <input id="driverId" type="hidden">
                <div class="mb-3"><label for="driverName" class="form-label">Nome</label><input id="driverName" class="form-control" maxlength="160" required></div>
                <div class="mb-3"><label for="driverCpf" class="form-label">CPF</label><input id="driverCpf" class="form-control" inputmode="numeric" maxlength="14" required></div>
                <div class="d-flex gap-2">
                  <button id="saveDriver" class="btn btn-primary" type="submit">Salvar</button>
                  <button id="cancelEdit" class="btn btn-outline-secondary d-none" type="button">Cancelar edição</button>
                </div>
              </form>
            </div>
          </div>
        </section>
      </div>
      <section class="mt-4" aria-labelledby="attachmentsTitle">
        <div class="card border-0 shadow-sm">
          <div class="card-body p-4">
            <h2 id="attachmentsTitle" class="h5 mb-1">Imagens e anexos</h2>
            <p class="text-secondary small mb-3">São aceitos JPEG, PNG ou PDF, até 10 MiB por arquivo.</p>
            <div id="attachmentLists" class="row g-3"></div>
          </div>
        </div>
      </section>
    </main>
  </div>
  <script src="${pageContext.request.contextPath}/assets/vendor/jquery.min.js"></script>
  <script src="${pageContext.request.contextPath}/assets/vendor/bootstrap.bundle.min.js"></script>
  <script src="${pageContext.request.contextPath}/assets/js/admin.js"></script>
</body>
</html>
