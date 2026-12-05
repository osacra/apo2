package apo2.controllers;

import apo2.model.Motorista;
import apo2.service.DuplicateCpfException;
import apo2.service.InputValidationException;
import apo2.service.MotoristaService;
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
import utils.JsonResponse;

/** API mínima de cadastro e consulta de motoristas. */
@WebServlet(name = "Apo2MotoristasController", urlPatterns = {"/api/motoristas"})
public final class MotoristasController extends Controller {
    private static final long serialVersionUID = 1L;
    private static final Logger LOGGER = Logger.getLogger(MotoristasController.class.getName());
    private final MotoristaService service = new MotoristaService();

    public String listar(HttpServletRequest request, HttpServletResponse response) throws IOException {
        try {
            List<Map<String, Object>> data = new ArrayList<>();
            for (Motorista motorista : service.listar()) data.add(toJson(motorista));
            return JsonResponse.success(response, data, "Motoristas listados com sucesso.", 200);
        } catch (SQLException | RuntimeException e) {
            LOGGER.log(Level.SEVERE, "Falha ao listar motoristas", e);
            return jsonError(response, 500, "ERR_DATABASE_ERROR", "Não foi possível listar os motoristas.");
        }
    }

    public String criar(HttpServletRequest request, HttpServletResponse response) throws IOException {
        Map<String, Object> payload = getPayload(request);
        String nome = stringValue(payload.get("nome"));
        String cpf = stringValue(payload.get("cpf"));
        try {
            Motorista motorista = service.criar(nome, cpf);
            return JsonResponse.success(response, toJson(motorista), "Motorista criado com sucesso.", 201);
        } catch (InputValidationException e) {
            return jsonError(response, 400, "ERR_VALIDATION", e.getMessage());
        } catch (DuplicateCpfException e) {
            return jsonError(response, 409, "ERR_CPF_ALREADY_EXISTS", e.getMessage());
        } catch (SQLException | RuntimeException e) {
            LOGGER.log(Level.SEVERE, "Falha ao criar motorista", e);
            return jsonError(response, 500, "ERR_DATABASE_ERROR", "Não foi possível criar o motorista.");
        }
    }

    private static String stringValue(Object value) {
        return value instanceof String ? (String) value : null;
    }

    private static Map<String, Object> toJson(Motorista motorista) {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("id", motorista.getId());
        data.put("nome", motorista.getNome());
        data.put("cpf", motorista.getCpf());
        return data;
    }
}
