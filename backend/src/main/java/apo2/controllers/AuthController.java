package apo2.controllers;

import apo2.model.Usuario;
import apo2.service.AuthService;
import apo2.service.InputValidationException;
import controllers.Controller;
import java.io.IOException;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.logging.Level;
import java.util.logging.Logger;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;

/** Autenticação de domínio APO2 sobre PostgreSQL e HttpSession do Tomcat. */
@WebServlet(name = "Apo2AuthController", urlPatterns = {"/api/auth/*"})
public final class AuthController extends Controller {
    private static final long serialVersionUID = 1L;
    private static final Logger LOGGER = Logger.getLogger(AuthController.class.getName());
    private final AuthService service = new AuthService();

    public String login(HttpServletRequest request, HttpServletResponse response) throws IOException {
        Map<String, Object> payload = getPayload(request);
        Object rawEmail = payload.get("email");
        Object rawPassword = payload.get("senha");
        String email = rawEmail instanceof String ? (String) rawEmail : null;
        String password = rawPassword instanceof String ? (String) rawPassword : null;
        try {
            Usuario usuario = service.autenticar(email, password);
            if (usuario == null) return ApiJsonResponse.error(response, 401, "E-mail ou senha inválidos.");

            HttpSession oldSession = request.getSession(false);
            if (oldSession != null) oldSession.invalidate();
            HttpSession session = request.getSession(true);
            request.changeSessionId();
            session.setMaxInactiveInterval(30 * 60);

            String grupo = "ADMIN".equals(usuario.getPerfil()) ? "admin" : "user";
            List<String> grupos = new ArrayList<>();
            grupos.add(grupo);
            Map<String, Object> principal = new LinkedHashMap<>();
            principal.put("idUsuario", usuario.getId());
            principal.put("nome", usuario.getNome());
            principal.put("email", usuario.getEmail());
            principal.put("perfil", usuario.getPerfil());
            principal.put("grupos", grupos);
            session.setAttribute("user", principal);

            Map<String, Object> data = new LinkedHashMap<>();
            data.put("usuario", publicUser(usuario));
            data.put("redirect", request.getContextPath() + ("ADMIN".equals(usuario.getPerfil()) ? "/admin" : "/usuario"));
            return ApiJsonResponse.success(response, data, "Login realizado com sucesso.", 200);
        } catch (InputValidationException e) {
            return ApiJsonResponse.error(response, 400, e.getMessage());
        } catch (SQLException | RuntimeException e) {
            LOGGER.log(Level.SEVERE, "Falha ao autenticar usuário", e);
            return ApiJsonResponse.error(response, 500, "Não foi possível validar as credenciais.");
        }
    }

    public String me(HttpServletRequest request, HttpServletResponse response) throws IOException {
        if (!ApiAuthorization.requireAuthenticated(request, response)) return null;
        Map<String, Object> user = ApiAuthorization.user(request);
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("id", ApiAuthorization.userId(user));
        data.put("nome", user.get("nome"));
        data.put("email", user.get("email"));
        data.put("perfil", user.get("perfil"));
        return ApiJsonResponse.success(response, data, "Sessão ativa.", 200);
    }

    public String logout(HttpServletRequest request, HttpServletResponse response) throws IOException {
        HttpSession session = request.getSession(false);
        if (session != null) session.invalidate();
        return ApiJsonResponse.success(response, null, "Sessão encerrada.", 200);
    }

    private static Map<String, Object> publicUser(Usuario usuario) {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("id", usuario.getId());
        data.put("nome", usuario.getNome());
        data.put("email", usuario.getEmail());
        data.put("perfil", usuario.getPerfil());
        return data;
    }
}
