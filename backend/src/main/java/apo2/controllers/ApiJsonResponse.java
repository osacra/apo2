package apo2.controllers;

import com.google.gson.Gson;
import com.google.gson.GsonBuilder;
import java.io.IOException;
import java.util.LinkedHashMap;
import java.util.Map;
import javax.servlet.http.HttpServletResponse;

/** Envelope de API APO2: status textual, mensagem e dados. */
public final class ApiJsonResponse {
    private static final Gson GSON = new GsonBuilder().disableHtmlEscaping().serializeNulls().create();

    private ApiJsonResponse() {}

    public static String success(HttpServletResponse response, Object data, String message, int httpStatus) throws IOException {
        return send(response, "success", message, data, httpStatus);
    }

    public static String error(HttpServletResponse response, int httpStatus, String message) throws IOException {
        return send(response, "error", message, null, httpStatus);
    }

    public static String send(HttpServletResponse response, String status, String message, Object data, int httpStatus)
            throws IOException {
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("status", status);
        payload.put("message", message);
        payload.put("data", data);
        String json = GSON.toJson(payload);
        if (response != null) {
            response.setStatus(httpStatus);
            response.setCharacterEncoding("UTF-8");
            response.setContentType("application/json; charset=UTF-8");
            response.getWriter().write(json);
            response.getWriter().flush();
        }
        return json;
    }
}
