package apo2.controllers;

import controllers.Controller;
import java.io.IOException;
import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

/** Servlet de entrada das rotas de interface do APO2; páginas JSP ficam sob WEB-INF. */
@WebServlet(name = "Apo2UiController", urlPatterns = {"/login", "/admin", "/usuario"})
public final class UiController extends Controller {
    private static final long serialVersionUID = 1L;

    public String login(HttpServletRequest request, HttpServletResponse response) throws ServletException, IOException {
        if (ApiAuthorization.user(request) != null) {
            String destination = ApiAuthorization.isAdmin(ApiAuthorization.user(request)) ? "/admin" : "/usuario";
            response.sendRedirect(request.getContextPath() + destination);
            return null;
        }
        return forward(request, response, "/WEB-INF/views/login.jsp");
    }

    public String admin(HttpServletRequest request, HttpServletResponse response) throws ServletException, IOException {
        if (!ApiAuthorization.requireAdmin(request, response)) return null;
        return forward(request, response, "/WEB-INF/views/admin.jsp");
    }

    public String usuario(HttpServletRequest request, HttpServletResponse response) throws ServletException, IOException {
        if (!ApiAuthorization.requireAuthenticated(request, response)) return null;
        if (ApiAuthorization.isAdmin(ApiAuthorization.user(request))) {
            response.sendRedirect(request.getContextPath() + "/admin");
            return null;
        }
        return forward(request, response, "/WEB-INF/views/usuario.jsp");
    }

    private static String forward(HttpServletRequest request, HttpServletResponse response, String path)
            throws ServletException, IOException {
        request.getRequestDispatcher(path).forward(request, response);
        return path;
    }
}
