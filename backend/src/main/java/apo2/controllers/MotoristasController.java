package apo2.controllers;

import apo2.model.Motorista;
import apo2.service.DuplicateCpfException;
import apo2.service.InputValidationException;
import apo2.service.MotoristaService;
import apo2.service.ResourceNotFoundException;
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

/** API de consulta de motoristas e CRUD restrito ao perfil Admin. */
@WebServlet(name = "Apo2MotoristasController", urlPatterns = {"/api/motoristas", "/api/motoristas/*"})
public final class MotoristasController extends Controller {
    private static final long serialVersionUID = 1L;
    private static final Logger LOGGER = Logger.getLogger(MotoristasController.class.getName());
    private final MotoristaService service = new MotoristaService();

    public String listar(HttpServletRequest request, HttpServletResponse response) throws IOException {
        if (!ApiAuthorization.requireAuthenticated(request, response)) return null;
        try {
            List<Map<String, Object>> data = new ArrayList<>();
            for (Motorista motorista : service.listar()) data.add(toJson(motorista));
            return ApiJsonResponse.success(response, data, "Motoristas listados com sucesso.", 200);
        } catch (SQLException | RuntimeException e) {
            LOGGER.log(Level.SEVERE, "Falha ao listar motoristas", e);
            return ApiJsonResponse.error(response, 500, "Não foi possível listar os motoristas.");
        }
    }

    public String criar(HttpServletRequest request, HttpServletResponse response) throws IOException {
        if (!ApiAuthorization.requireAdmin(request, response)) return null;
        Map<String, Object> payload = getPayload(request);
        try {
            Motorista motorista = service.criar(stringValue(payload.get("nome")), stringValue(payload.get("cpf")));
            return ApiJsonResponse.success(response, toJson(motorista), "Motorista criado com sucesso.", 201);
        } catch (InputValidationException e) {
            return ApiJsonResponse.error(response, 400, e.getMessage());
        } catch (DuplicateCpfException e) {
            return ApiJsonResponse.error(response, 409, e.getMessage());
        } catch (SQLException | RuntimeException e) {
            LOGGER.log(Level.SEVERE, "Falha ao criar motorista", e);
            return ApiJsonResponse.error(response, 500, "Não foi possível criar o motorista.");
        }
    }

    public String atualizar(HttpServletRequest request, HttpServletResponse response) throws IOException {
        if (!ApiAuthorization.requireAdmin(request, response)) return null;
        Map<String, Object> payload = getPayload(request);
        try {
            long id = parseId(getRouteParams(request).get("id"));
            Motorista motorista = service.atualizar(id, stringValue(payload.get("nome")), stringValue(payload.get("cpf")));
            return ApiJsonResponse.success(response, toJson(motorista), "Motorista atualizado com sucesso.", 200);
        } catch (InputValidationException e) {
            return ApiJsonResponse.error(response, 400, e.getMessage());
        } catch (DuplicateCpfException e) {
            return ApiJsonResponse.error(response, 409, e.getMessage());
        } catch (ResourceNotFoundException e) {
            return ApiJsonResponse.error(response, 404, e.getMessage());
        } catch (SQLException | RuntimeException e) {
            LOGGER.log(Level.SEVERE, "Falha ao atualizar motorista", e);
            return ApiJsonResponse.error(response, 500, "Não foi possível atualizar o motorista.");
        }
    }

    public String excluir(HttpServletRequest request, HttpServletResponse response) throws IOException {
        if (!ApiAuthorization.requireAdmin(request, response)) return null;
        try {
            long id = parseId(getRouteParams(request).get("id"));
            service.excluir(id);
            return ApiJsonResponse.success(response, Map.of("id", id), "Motorista excluído com sucesso.", 200);
        } catch (InputValidationException e) {
            return ApiJsonResponse.error(response, 400, e.getMessage());
        } catch (ResourceNotFoundException e) {
            return ApiJsonResponse.error(response, 404, e.getMessage());
        } catch (SQLException e) {
            if ("23503".equals(e.getSQLState())) {
                return ApiJsonResponse.error(response, 409, "Não é possível excluir o motorista enquanto houver solicitações ou arquivos associados.");
            }
            LOGGER.log(Level.SEVERE, "Falha ao excluir motorista", e);
            return ApiJsonResponse.error(response, 500, "Não foi possível excluir o motorista.");
        } catch (RuntimeException e) {
            LOGGER.log(Level.SEVERE, "Falha ao excluir motorista", e);
            return ApiJsonResponse.error(response, 500, "Não foi possível excluir o motorista.");
        }
    }

    private static long parseId(String value) {
        try {
            long id = new BigDecimal(value).longValueExact();
            if (id <= 0) throw new NumberFormatException();
            return id;
        } catch (RuntimeException e) {
            throw new InputValidationException("O id do motorista deve ser um inteiro positivo.");
        }
    }

    private static String stringValue(Object value) { return value instanceof String ? (String) value : null; }

    private static Map<String, Object> toJson(Motorista motorista) {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("id", motorista.getId());
        data.put("nome", motorista.getNome());
        data.put("cpf", motorista.getCpf());
        return data;
    }
}
