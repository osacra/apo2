package apo2.controllers;

import apo2.model.SolicitacaoLiberacao;
import apo2.service.InputValidationException;
import apo2.service.ResourceNotFoundException;
import apo2.service.SolicitacaoLiberacaoService;
import controllers.Controller;
import java.io.IOException;
import java.math.BigDecimal;
import java.sql.SQLException;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.logging.Level;
import java.util.logging.Logger;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import utils.JsonResponse;

/** API mínima para persistir e consultar solicitações de liberação. */
@WebServlet(name = "Apo2SolicitacoesLiberacaoController", urlPatterns = {
    "/api/solicitacoes-liberacao", "/api/solicitacoes-liberacao/*"
})
public final class SolicitacoesLiberacaoController extends Controller {
    private static final long serialVersionUID = 1L;
    private static final Logger LOGGER = Logger.getLogger(SolicitacoesLiberacaoController.class.getName());
    private final SolicitacaoLiberacaoService service = new SolicitacaoLiberacaoService();

    public String criar(HttpServletRequest request, HttpServletResponse response) throws IOException {
        Map<String, Object> payload = getPayload(request);
        try {
            long motoristaId = parseId(payload.get("motoristaId"), "motoristaId");
            Object rawFinalidade = payload.get("finalidade");
            String finalidade = rawFinalidade instanceof String ? (String) rawFinalidade : null;
            SolicitacaoLiberacao created = service.criar(motoristaId, finalidade);
            return JsonResponse.success(response, toJson(created), "Solicitação registrada com sucesso.", 201);
        } catch (InputValidationException e) {
            return jsonError(response, 400, "ERR_VALIDATION", e.getMessage());
        } catch (ResourceNotFoundException e) {
            return jsonError(response, 404, "ERR_NOT_FOUND", e.getMessage());
        } catch (SQLException | RuntimeException e) {
            LOGGER.log(Level.SEVERE, "Falha ao criar solicitação de liberação", e);
            return jsonError(response, 500, "ERR_DATABASE_ERROR", "Não foi possível criar a solicitação.");
        }
    }

    public String buscar(HttpServletRequest request, HttpServletResponse response) throws IOException {
        try {
            String rawId = getRouteParams(request).get("id");
            long id = parseId(rawId, "id");
            return JsonResponse.success(response, toJson(service.buscar(id)), "Solicitação encontrada.", 200);
        } catch (InputValidationException e) {
            return jsonError(response, 400, "ERR_VALIDATION", e.getMessage());
        } catch (ResourceNotFoundException e) {
            return jsonError(response, 404, "ERR_NOT_FOUND", e.getMessage());
        } catch (SQLException | RuntimeException e) {
            LOGGER.log(Level.SEVERE, "Falha ao consultar solicitação de liberação", e);
            return jsonError(response, 500, "ERR_DATABASE_ERROR", "Não foi possível consultar a solicitação.");
        }
    }

    private static long parseId(Object value, String fieldName) {
        if (value == null) throw new InputValidationException(fieldName + " é obrigatório e deve ser um inteiro positivo.");
        try {
            long id;
            if (value instanceof Number) {
                id = new BigDecimal(value.toString()).longValueExact();
            } else {
                id = Long.parseLong(value.toString());
            }
            if (id <= 0) throw new NumberFormatException("id não positivo");
            return id;
        } catch (NumberFormatException | ArithmeticException e) {
            throw new InputValidationException(fieldName + " deve ser um inteiro positivo.");
        }
    }

    private static Map<String, Object> toJson(SolicitacaoLiberacao solicitacao) {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("id", solicitacao.getId());
        data.put("motoristaId", solicitacao.getMotoristaId());
        data.put("motoristaNome", solicitacao.getMotoristaNome());
        data.put("finalidade", solicitacao.getFinalidade());
        data.put("status", solicitacao.getStatus());
        data.put("criadaEm", solicitacao.getCriadaEm());
        return data;
    }
}
