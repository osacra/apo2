package apo2.controllers;

import java.io.IOException;
import java.util.Map;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import controllers.Controller;

/** Endpoint técnico mínimo para confirmar a integração do ZTF_J2EE com APO2. */
@WebServlet(name = "Apo2HealthController", urlPatterns = {"/api/health"})
public final class HealthController extends Controller {

    private static final long serialVersionUID = 1L;

    public String status(HttpServletRequest request, HttpServletResponse response) throws IOException {
        Map<String, Object> data = Map.of(
                "service", "apo2-api",
                "status", "UP"
        );
        return jsonSuccess(response, data, "API disponível");
    }
}
