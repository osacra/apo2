package apo2.controllers;

import java.io.IOException;
import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import utils.RequestHelper;

/** Valida a identidade estabelecida no servidor antes de executar operações de domínio. */
public final class ApiAuthorization {
    private ApiAuthorization() {}

    public static Map<String, Object> user(HttpServletRequest request) {
        Map<String, Object> user = RequestHelper.getSessionUser(request);
        return user == null || userId(user) <= 0 ? null : user;
    }

    public static long userId(Map<String, Object> user) {
        if (user == null) return 0;
        Object value = user.get("idUsuario");
        try {
            if (value instanceof Number) return new BigDecimal(value.toString()).longValueExact();
            return Long.parseLong(String.valueOf(value));
        } catch (RuntimeException e) {
            return 0;
        }
    }

    public static boolean isAdmin(Map<String, Object> user) {
        if (user == null) return false;
        if ("ADMIN".equalsIgnoreCase(String.valueOf(user.get("perfil")))) return true;
        Object groups = user.get("grupos");
        if (groups instanceof List<?>) {
            for (Object group : (List<?>) groups) if ("admin".equalsIgnoreCase(String.valueOf(group))) return true;
        }
        return false;
    }

    public static boolean requireAuthenticated(HttpServletRequest request, HttpServletResponse response) throws IOException {
        if (user(request) != null) return true;
        ApiJsonResponse.error(response, 401, "Autenticação necessária para acessar este recurso.");
        return false;
    }

    public static boolean requireAdmin(HttpServletRequest request, HttpServletResponse response) throws IOException {
        if (!requireAuthenticated(request, response)) return false;
        if (isAdmin(user(request))) return true;
        ApiJsonResponse.error(response, 403, "Seu perfil não pode executar esta operação administrativa.");
        return false;
    }
}
