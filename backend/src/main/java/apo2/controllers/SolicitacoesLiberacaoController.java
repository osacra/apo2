package apo2.controllers;

import apo2.model.SolicitacaoLiberacao;
import apo2.service.InputValidationException;
import apo2.service.ResourceNotFoundException;
import apo2.service.SolicitacaoLiberacaoService;
import controllers.Controller;
import java.io.IOException;
import java.math.BigDecimal;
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

/** API de solicitações vinculadas ao usuário que as criou. */
@WebServlet(name = "Apo2SolicitacoesLiberacaoController", urlPatterns = {
    "/api/solicitacoes-liberacao", "/api/solicitacoes-liberacao/*"
})
public final class SolicitacoesLiberacaoController extends Controller {
    private static final long serialVersionUID = 1L;
    private static final Logger LOGGER = Logger.getLogger(SolicitacoesLiberacaoController.class.getName());
    private final SolicitacaoLiberacaoService service = new SolicitacaoLiberacaoService();

    public String criar(HttpServletRequest request, HttpServletResponse response) throws IOException {
        Map<String, Object> user = ApiAuthorization.user(request);
        if (!ApiAuthorization.requireAuthenticated(request, response)) return null;
        Map<String, Object> payload = getPayload(request);
        try {
            long motoristaId = parseId(payload.get("motoristaId"), "motoristaId");
            Object rawFinalidade = payload.get("finalidade");
            String finalidade = rawFinalidade instanceof String ? (String) rawFinalidade : null;
            SolicitacaoLiberacao created = service.criar(motoristaId, ApiAuthorization.userId(user), finalidade);
            return ApiJsonResponse.success(response, toJson(created), "Solicitação registrada com sucesso.", 201);
        } catch (InputValidationException e) {
            return ApiJsonResponse.error(response, 400, e.getMessage());
        } catch (ResourceNotFoundException e) {
            return ApiJsonResponse.error(response, 404, e.getMessage());
        } catch (SQLException | RuntimeException e) {
            LOGGER.log(Level.SEVERE, "Falha ao criar solicitação de liberação", e);
            return ApiJsonResponse.error(response, 500, "Não foi possível criar a solicitação.");
        }
    }

    public String listar(HttpServletRequest request, HttpServletResponse response) throws IOException {
        Map<String, Object> user = ApiAuthorization.user(request);
        if (!ApiAuthorization.requireAuthenticated(request, response)) return null;
        try {
            List<Map<String, Object>> rows = new ArrayList<>();
            for (SolicitacaoLiberacao value : service.listar(ApiAuthorization.userId(user), ApiAuthorization.isAdmin(user))) {
                rows.add(toJson(value));
            }
            return ApiJsonResponse.success(response, rows, "Solicitações listadas com sucesso.", 200);
        } catch (SQLException | RuntimeException e) {
            LOGGER.log(Level.SEVERE, "Falha ao listar solicitações", e);
            return ApiJsonResponse.error(response, 500, "Não foi possível listar as solicitações.");
        }
    }

    public String buscar(HttpServletRequest request, HttpServletResponse response) throws IOException {
        Map<String, Object> user = ApiAuthorization.user(request);
        if (!ApiAuthorization.requireAuthenticated(request, response)) return null;
        try {
            String rawId = getRouteParams(request).get("id");
            long id = parseId(rawId, "id");
            SolicitacaoLiberacao found = service.buscar(id, ApiAuthorization.userId(user), ApiAuthorization.isAdmin(user));
            return ApiJsonResponse.success(response, toJson(found), "Solicitação encontrada.", 200);
        } catch (InputValidationException e) {
            return ApiJsonResponse.error(response, 400, e.getMessage());
        } catch (ResourceNotFoundException e) {
            return ApiJsonResponse.error(response, 404, e.getMessage());
        } catch (SQLException | RuntimeException e) {
            LOGGER.log(Level.SEVERE, "Falha ao consultar solicitação de liberação", e);
            return ApiJsonResponse.error(response, 500, "Não foi possível consultar a solicitação.");
        }
    }

    private static long parseId(Object value, String fieldName) {
        if (value == null) throw new InputValidationException(fieldName + " é obrigatório e deve ser um inteiro positivo.");
        try {
            long id = value instanceof Number ? new BigDecimal(value.toString()).longValueExact() : Long.parseLong(value.toString());
            if (id <= 0) throw new NumberFormatException();
            return id;
        } catch (NumberFormatException | ArithmeticException e) {
            throw new InputValidationException(fieldName + " deve ser um inteiro positivo.");
        }
    }

    private static Map<String, Object> toJson(SolicitacaoLiberacao value) {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("id", value.getId());
        data.put("motoristaId", value.getMotoristaId());
        data.put("motoristaNome", value.getMotoristaNome());
        data.put("finalidade", value.getFinalidade());
        data.put("status", value.getStatus());
        data.put("criadaEm", value.getCriadaEm());
        return data;
    }
}
