package apo2.controllers;

import apo2.model.ArquivoMotorista;
import apo2.service.ArquivoMotoristaService;
import apo2.service.InputValidationException;
import apo2.service.ResourceNotFoundException;
import apo2.service.UploadTooLargeException;
import controllers.Controller;
import java.io.IOException;
import java.io.InputStream;
import java.math.BigDecimal;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.logging.Level;
import java.util.logging.Logger;
import javax.servlet.ServletException;
import javax.servlet.annotation.MultipartConfig;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.Part;

/** Upload/download APO2 com arquivos fora da área pública e autorização no servidor. */
@WebServlet(name = "Apo2ArquivosController", urlPatterns = {"/api/arquivos", "/api/arquivos/*"})
@MultipartConfig(fileSizeThreshold = 0, maxFileSize = 10L * 1024 * 1024, maxRequestSize = 12L * 1024 * 1024)
public final class ArquivosController extends Controller {
    private static final long serialVersionUID = 1L;
    private static final Logger LOGGER = Logger.getLogger(ArquivosController.class.getName());
    private final ArquivoMotoristaService service = new ArquivoMotoristaService();

    public String upload(HttpServletRequest request, HttpServletResponse response) throws IOException, ServletException {
        if (!ApiAuthorization.requireAdmin(request, response)) return null;
        try {
            long motoristaId = parseId(request.getParameter("motoristaId"), "motoristaId");
            Part part = request.getPart("arquivo");
            long userId = ApiAuthorization.userId(ApiAuthorization.user(request));
            ArquivoMotorista created = service.upload(request, motoristaId, userId, part);
            return ApiJsonResponse.success(response, publicJson(created, request), "Arquivo enviado com sucesso.", 201);
        } catch (UploadTooLargeException e) {
            return ApiJsonResponse.error(response, 413, e.getMessage());
        } catch (InputValidationException e) {
            return ApiJsonResponse.error(response, 400, e.getMessage());
        } catch (ResourceNotFoundException e) {
            return ApiJsonResponse.error(response, 404, e.getMessage());
        } catch (IllegalStateException e) {
            return ApiJsonResponse.error(response, 413, "A requisição excede o limite de upload permitido.");
        } catch (SQLException e) {
            if ("23503".equals(e.getSQLState())) return ApiJsonResponse.error(response, 404, "Motorista ou usuário não encontrado.");
            LOGGER.log(Level.SEVERE, "Falha ao persistir metadados de arquivo", e);
            return ApiJsonResponse.error(response, 500, "Não foi possível registrar o arquivo.");
        } catch (IOException | RuntimeException e) {
            LOGGER.log(Level.SEVERE, "Falha no upload de arquivo", e);
            return ApiJsonResponse.error(response, 500, "Não foi possível armazenar o arquivo.");
        }
    }

    public String listar(HttpServletRequest request, HttpServletResponse response) throws IOException {
        if (!ApiAuthorization.requireAuthenticated(request, response)) return null;
        try {
            long motoristaId = parseId(request.getParameter("motoristaId"), "motoristaId");
            List<Map<String, Object>> files = new ArrayList<>();
            for (ArquivoMotorista file : service.listar(motoristaId)) files.add(publicJson(file, request));
            return ApiJsonResponse.success(response, files, "Arquivos listados com sucesso.", 200);
        } catch (InputValidationException e) {
            return ApiJsonResponse.error(response, 400, e.getMessage());
        } catch (ResourceNotFoundException e) {
            return ApiJsonResponse.error(response, 404, e.getMessage());
        } catch (SQLException | RuntimeException e) {
            LOGGER.log(Level.SEVERE, "Falha ao listar arquivos", e);
            return ApiJsonResponse.error(response, 500, "Não foi possível listar os arquivos.");
        }
    }

    public String download(HttpServletRequest request, HttpServletResponse response) throws IOException {
        if (!ApiAuthorization.requireAuthenticated(request, response)) return null;
        try {
            long id = parseId(getRouteParams(request).get("id"), "id");
            ArquivoMotorista file = service.buscar(id);
            Path path = service.caminhoPrivado(request, file);
            response.setStatus(HttpServletResponse.SC_OK);
            response.setCharacterEncoding("UTF-8");
            response.setContentType(file.getMimeType());
            response.setHeader("X-Content-Type-Options", "nosniff");
            response.setHeader("Cache-Control", "private, no-store, max-age=0");
            response.setHeader("Pragma", "no-cache");
            response.setHeader("Content-Disposition", contentDisposition(file.getNomeOriginal()));
            response.setContentLengthLong(file.getTamanhoBytes());
            try (InputStream input = Files.newInputStream(path)) { input.transferTo(response.getOutputStream()); }
            return null;
        } catch (InputValidationException e) {
            return ApiJsonResponse.error(response, 400, e.getMessage());
        } catch (ResourceNotFoundException e) {
            return ApiJsonResponse.error(response, 404, e.getMessage());
        } catch (SQLException e) {
            LOGGER.log(Level.SEVERE, "Falha ao consultar metadados de arquivo", e);
            return ApiJsonResponse.error(response, 500, "Não foi possível localizar o arquivo.");
        } catch (IOException e) {
            LOGGER.log(Level.SEVERE, "Falha ao ler arquivo protegido", e);
            return ApiJsonResponse.error(response, 404, "Arquivo não encontrado no armazenamento protegido.");
        }
    }

    private static long parseId(String value, String name) {
        try {
            long id = new BigDecimal(value).longValueExact();
            if (id <= 0) throw new NumberFormatException();
            return id;
        } catch (RuntimeException e) {
            throw new InputValidationException(name + " deve ser um inteiro positivo.");
        }
    }

    private static Map<String, Object> publicJson(ArquivoMotorista file, HttpServletRequest request) {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("id", file.getId());
        data.put("motoristaId", file.getMotoristaId());
        data.put("nome", file.getNomeOriginal());
        data.put("mimeType", file.getMimeType());
        data.put("tamanhoBytes", file.getTamanhoBytes());
        data.put("criadoEm", file.getCriadoEm());
        data.put("downloadUrl", request.getContextPath() + "/api/arquivos/" + file.getId());
        return data;
    }

    private static String contentDisposition(String filename) {
        String safe = filename.replaceAll("[\\p{Cntrl}]", "_").replace('"', '_').replace('\\', '_');
        String encoded = URLEncoder.encode(safe, StandardCharsets.UTF_8).replace("+", "%20");
        return "attachment; filename=\"download\"; filename*=UTF-8''" + encoded;
    }
}
