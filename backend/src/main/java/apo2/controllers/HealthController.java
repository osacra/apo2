package apo2.controllers;

import controllers.Controller;
import java.io.IOException;
import java.util.Map;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

/** Endpoint técnico para confirmar integração do ZTF_J2EE com APO2. */
@WebServlet(name = "Apo2HealthController", urlPatterns = {"/api/health"})
public final class HealthController extends Controller {
    private static final long serialVersionUID = 1L;

    public String status(HttpServletRequest request, HttpServletResponse response) throws IOException {
        Map<String, Object> data = Map.of("service", "apo2-api", "status", "UP");
        return ApiJsonResponse.success(response, data, "API disponível.", 200);
    }
}
