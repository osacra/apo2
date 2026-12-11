package apo2.controllers;

import com.google.gson.JsonElement;
import com.google.gson.JsonNull;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.OutputStreamWriter;
import java.io.PrintWriter;
import java.nio.charset.Charset;
import java.nio.charset.StandardCharsets;
import javax.servlet.Filter;
import javax.servlet.FilterChain;
import javax.servlet.FilterConfig;
import javax.servlet.ServletException;
import javax.servlet.ServletOutputStream;
import javax.servlet.WriteListener;
import javax.servlet.annotation.WebFilter;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpServletResponseWrapper;

/** Normaliza também erros ACL emitidos pelo JsonResponse legado do ZTF. */
@WebFilter(filterName = "Apo2ApiJsonContractFilter", urlPatterns = "/api/*")
public final class ApiJsonContractFilter implements Filter {
    @Override public void init(FilterConfig filterConfig) {}
    @Override public void destroy() {}

    @Override
    public void doFilter(javax.servlet.ServletRequest request, javax.servlet.ServletResponse response,
            FilterChain chain) throws IOException, ServletException {
        HttpServletRequest httpRequest = (HttpServletRequest) request;
        HttpServletResponse httpResponse = (HttpServletResponse) response;
        BufferedResponse buffered = new BufferedResponse(httpResponse);
        chain.doFilter(httpRequest, buffered);
        buffered.flushBuffer();
        byte[] body = buffered.body();
        String contentType = buffered.getContentType();

        if (contentType != null && contentType.toLowerCase(java.util.Locale.ROOT).contains("application/json")) {
            Charset charset = charset(buffered.getCharacterEncoding());
            String text = new String(body, charset);
            try {
                JsonElement parsed = JsonParser.parseString(text);
                if (parsed.isJsonObject()) {
                    JsonObject source = parsed.getAsJsonObject();
                    JsonElement oldStatus = source.get("status");
                    if (oldStatus != null && oldStatus.isJsonPrimitive() && oldStatus.getAsJsonPrimitive().isBoolean()) {
                        boolean success = oldStatus.getAsBoolean();
                        JsonObject normalized = new JsonObject();
                        normalized.addProperty("status", success ? "success" : "error");
                        JsonElement message = source.get("message");
                        normalized.add("message", message == null ? JsonNull.INSTANCE : message);
                        JsonElement data = source.get("data");
                        if (!success && (data == null || data.isJsonNull()) && source.has("details")) {
                            data = source.get("details");
                        }
                        normalized.add("data", data == null ? JsonNull.INSTANCE : data);
                        body = normalized.toString().getBytes(charset);
                    }
                }
            } catch (RuntimeException ignored) {
                // Não converter uma resposta JSON já produzida que não seja um objeto reconhecido.
            }
            httpResponse.resetBuffer();
            httpResponse.setCharacterEncoding(charset.name());
            httpResponse.setContentType("application/json; charset=" + charset.name());
            httpResponse.setContentLengthLong(body.length);
        }
        if (body.length > 0) httpResponse.getOutputStream().write(body);
        httpResponse.getOutputStream().flush();
    }

    private static Charset charset(String name) {
        try { return name == null ? StandardCharsets.UTF_8 : Charset.forName(name); }
        catch (RuntimeException e) { return StandardCharsets.UTF_8; }
    }

    private static final class BufferedResponse extends HttpServletResponseWrapper {
        private final ByteArrayOutputStream bytes = new ByteArrayOutputStream();
        private ServletOutputStream output;
        private PrintWriter writer;
        private boolean writerSelected;
        private boolean streamSelected;

        BufferedResponse(HttpServletResponse response) { super(response); }

        @Override public ServletOutputStream getOutputStream() {
            if (writerSelected) throw new IllegalStateException("getWriter() já foi chamado");
            streamSelected = true;
            if (output == null) {
                output = new ServletOutputStream() {
                    @Override public void write(int value) { bytes.write(value); }
                    @Override public void write(byte[] value, int offset, int length) { bytes.write(value, offset, length); }
                    @Override public boolean isReady() { return true; }
                    @Override public void setWriteListener(WriteListener listener) {
                        if (listener != null) {
                            try { listener.onWritePossible(); }
                            catch (IOException e) { listener.onError(e); }
                        }
                    }
                };
            }
            return output;
        }

        @Override public PrintWriter getWriter() throws IOException {
            if (streamSelected) throw new IllegalStateException("getOutputStream() já foi chamado");
            writerSelected = true;
            if (writer == null) writer = new PrintWriter(new OutputStreamWriter(bytes, charset(getCharacterEncoding())));
            return writer;
        }

        @Override public void flushBuffer() throws IOException {
            if (writer != null) writer.flush();
            if (output != null) output.flush();
        }

        @Override public void resetBuffer() {
            bytes.reset();
            if (writer != null) writer = new PrintWriter(new OutputStreamWriter(bytes, charset(getCharacterEncoding())));
        }

        byte[] body() { return bytes.toByteArray(); }
    }
}
