<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<!doctype html>
<html lang="pt-BR">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Entrar — APO2</title>
  <link rel="stylesheet" href="${pageContext.request.contextPath}/assets/vendor/bootstrap.min.css">
  <link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/apo2.css">
</head>
<body class="login-page">
  <main id="loginApp" class="container min-vh-100 d-flex align-items-center justify-content-center px-3"
        data-context-path="${pageContext.request.contextPath}">
    <section class="card login-card shadow-sm border-0" aria-labelledby="login-title">
      <div class="card-body p-4 p-md-5">
        <a class="brand-lockup" href="${pageContext.request.contextPath}/login" aria-label="APO2">
          <span class="brand-mark">A</span><span>APO2</span>
        </a>
        <p class="eyebrow mt-4 mb-2">Gestão de acesso</p>
        <h1 id="login-title" class="h3 mb-2">Acesse sua conta</h1>
        <p class="text-secondary mb-4">Entre para consultar motoristas ou administrar cadastros.</p>
        <div id="loginFeedback" class="alert d-none" role="alert"></div>
        <form id="loginForm" novalidate>
          <div class="mb-3">
            <label for="email" class="form-label">E-mail</label>
            <input id="email" name="email" type="email" class="form-control form-control-lg"
                   autocomplete="username" required maxlength="255">
          </div>
          <div class="mb-4">
            <label for="senha" class="form-label">Senha</label>
            <input id="senha" name="senha" type="password" class="form-control form-control-lg"
                   autocomplete="current-password" required>
          </div>
          <button id="loginSubmit" type="submit" class="btn btn-primary btn-lg w-100">Entrar</button>
        </form>
        <p class="small text-secondary mt-4 mb-0">APO2 — sistema acadêmico de solicitações de liberação.</p>
      </div>
    </section>
  </main>
  <script src="${pageContext.request.contextPath}/assets/vendor/jquery.min.js"></script>
  <script src="${pageContext.request.contextPath}/assets/vendor/bootstrap.bundle.min.js"></script>
  <script src="${pageContext.request.contextPath}/assets/js/login.js"></script>
</body>
</html>
