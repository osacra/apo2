<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<!doctype html>
<html lang="pt-BR">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Área do usuário — APO2</title>
  <link rel="stylesheet" href="${pageContext.request.contextPath}/assets/vendor/bootstrap.min.css">
  <link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/apo2.css">
</head>
<body>
  <div id="userApp" data-context-path="${pageContext.request.contextPath}">
    <nav class="navbar navbar-expand-lg navbar-dark app-navbar">
      <div class="container-xl">
        <a class="navbar-brand fw-semibold" href="${pageContext.request.contextPath}/usuario"><span class="brand-mark me-2">A</span>APO2</a>
        <div class="d-flex align-items-center gap-3 ms-auto">
          <span id="userName" class="navbar-text"></span>
          <button id="logoutButton" class="btn btn-outline-light btn-sm" type="button">Sair</button>
        </div>
      </div>
    </nav>
    <main class="container-xl py-4 py-lg-5">
      <header class="page-heading mb-4">
        <p class="eyebrow mb-2">Área do usuário</p>
        <h1 class="h2 mb-2">Motoristas e solicitações</h1>
        <p class="text-secondary mb-0">Consulte os motoristas disponíveis e acompanhe seus pedidos de liberação.</p>
      </header>
      <div id="userFeedback" class="alert d-none" role="status"></div>
      <section class="mb-5" aria-labelledby="motoristasTitle">
        <div class="d-flex justify-content-between align-items-center mb-3">
          <h2 id="motoristasTitle" class="h4 mb-0">Motoristas disponíveis</h2>
          <button id="refreshMotoristas" class="btn btn-outline-primary btn-sm" type="button">Atualizar</button>
        </div>
        <div id="motoristaCards" class="row g-3"><div class="col-12 text-secondary">Carregando...</div></div>
      </section>
      <div class="row g-4">
        <section class="col-12 col-lg-5" aria-labelledby="requestTitle">
          <div class="card border-0 shadow-sm h-100">
            <div class="card-body p-4">
              <h2 id="requestTitle" class="h5 mb-3">Solicitar liberação</h2>
              <form id="requestForm">
                <div class="mb-3"><label for="requestDriver" class="form-label">Motorista</label><select id="requestDriver" class="form-select" required><option value="">Selecione</option></select></div>
                <div class="mb-3"><label for="requestPurpose" class="form-label">Finalidade</label><textarea id="requestPurpose" class="form-control" rows="4" maxlength="2000" required></textarea></div>
                <button id="sendRequest" class="btn btn-primary" type="submit">Enviar solicitação</button>
              </form>
              <p class="small text-secondary mt-3 mb-0">O pedido é registrado como SOLICITADA e aguarda avaliação.</p>
            </div>
          </div>
        </section>
        <section class="col-12 col-lg-7" aria-labelledby="requestsTitle">
          <div class="card border-0 shadow-sm h-100">
            <div class="card-header bg-white d-flex justify-content-between align-items-center py-3">
              <h2 id="requestsTitle" class="h5 mb-0">Minhas solicitações</h2>
              <button id="refreshRequests" class="btn btn-outline-primary btn-sm" type="button">Atualizar</button>
            </div>
            <div class="table-responsive"><table class="table align-middle mb-0"><thead><tr><th>ID</th><th>Motorista</th><th>Finalidade</th><th>Status</th></tr></thead><tbody id="requestTableBody"><tr><td colspan="4" class="text-secondary p-4">Carregando...</td></tr></tbody></table></div>
          </div>
        </section>
      </div>
    </main>
  </div>
  <script src="${pageContext.request.contextPath}/assets/vendor/jquery.min.js"></script>
  <script src="${pageContext.request.contextPath}/assets/vendor/bootstrap.bundle.min.js"></script>
  <script src="${pageContext.request.contextPath}/assets/js/usuario.js"></script>
</body>
</html>
