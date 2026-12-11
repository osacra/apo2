package apo2.service;

import apo2.model.ArquivoMotorista;
import apo2.repository.ArquivoMotoristaRepository;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.file.AtomicMoveNotSupportedException;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.nio.file.StandardOpenOption;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.Locale;
import java.util.Objects;
import java.util.UUID;
import javax.servlet.ServletContext;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.Part;

/** Valida e grava anexos fora do webapp; o banco guarda apenas metadados e uma chave UUID. */
public final class ArquivoMotoristaService {
    public static final long MAX_BYTES = 10L * 1024 * 1024;
    private final ArquivoMotoristaRepository repository;
    private final MotoristaService motoristas;

    public ArquivoMotoristaService() { this(new ArquivoMotoristaRepository(), new MotoristaService()); }

    public ArquivoMotoristaService(ArquivoMotoristaRepository repository, MotoristaService motoristas) {
        this.repository = Objects.requireNonNull(repository);
        this.motoristas = Objects.requireNonNull(motoristas);
    }

    public ArquivoMotorista upload(HttpServletRequest request, long motoristaId, long usuarioId, Part part)
            throws IOException, SQLException {
        if (motoristaId <= 0 || usuarioId <= 0) throw new InputValidationException("Motorista e usuário são obrigatórios.");
        if (part == null) throw new InputValidationException("Selecione um arquivo para enviar.");
        if (part.getSize() < 1) throw new InputValidationException("O arquivo não pode estar vazio.");
        if (part.getSize() > MAX_BYTES) throw new UploadTooLargeException("O arquivo excede o limite de 10 MiB.");
        motoristas.buscar(motoristaId);

        String originalName = sanitizeFilename(part.getSubmittedFileName());
        Path root = storageRoot(request.getServletContext());
        Files.createDirectories(root);
        Path realRoot = root.toRealPath();
        ensureOutsideWebapp(realRoot, request.getServletContext());
        Path temporary = Files.createTempFile(realRoot, ".apo2-upload-", ".part");
        UUID storageKey = UUID.randomUUID();
        Path target = realRoot.resolve(storageKey.toString()).normalize();
        if (!target.startsWith(realRoot)) throw new IOException("Chave de armazenamento inválida.");

        long bytesWritten = 0;
        MessageDigest digest = sha256();
        byte[] prefix = new byte[8];
        int prefixLength;
        String mimeType;
        boolean promoted = false;
        try {
            try (InputStream input = part.getInputStream();
                 OutputStream output = Files.newOutputStream(temporary, StandardOpenOption.TRUNCATE_EXISTING,
                         StandardOpenOption.WRITE)) {
                prefixLength = input.read(prefix);
                if (prefixLength < 0) prefixLength = 0;
                mimeType = detectMime(prefix, prefixLength);
                if (mimeType == null) throw new InputValidationException("Tipo de arquivo não permitido. Use JPEG, PNG ou PDF.");
                String declared = part.getContentType();
                if (declared != null && !declared.isBlank() && !"application/octet-stream".equalsIgnoreCase(declared)
                        && !mimeType.equalsIgnoreCase(declared.split(";", 2)[0].trim())) {
                    throw new InputValidationException("O conteúdo do arquivo não corresponde ao tipo declarado.");
                }
                if (prefixLength > 0) {
                    output.write(prefix, 0, prefixLength);
                    digest.update(prefix, 0, prefixLength);
                    bytesWritten += prefixLength;
                }
                byte[] buffer = new byte[8192];
                int count;
                while ((count = input.read(buffer)) != -1) {
                    bytesWritten += count;
                    if (bytesWritten > MAX_BYTES) throw new UploadTooLargeException("O arquivo excede o limite de 10 MiB.");
                    output.write(buffer, 0, count);
                    digest.update(buffer, 0, count);
                }
            }
            if (bytesWritten < 1) throw new InputValidationException("O arquivo não pode estar vazio.");
            try {
                Files.move(temporary, target, StandardCopyOption.ATOMIC_MOVE);
            } catch (AtomicMoveNotSupportedException e) {
                Files.move(temporary, target);
            }
            promoted = true;
            String sha256 = HexFormat.of().formatHex(digest.digest());
            try {
                return repository.criar(motoristaId, usuarioId, storageKey, originalName, mimeType, bytesWritten, sha256);
            } catch (SQLException | RuntimeException e) {
                Files.deleteIfExists(target);
                promoted = false;
                throw e;
            }
        } finally {
            Files.deleteIfExists(temporary);
            if (!promoted) Files.deleteIfExists(target);
        }
    }

    public List<ArquivoMotorista> listar(long motoristaId) throws SQLException {
        if (motoristaId <= 0) throw new InputValidationException("motoristaId deve ser um inteiro positivo.");
        motoristas.buscar(motoristaId);
        return repository.listarPorMotorista(motoristaId);
    }

    public ArquivoMotorista buscar(long id) throws SQLException {
        if (id <= 0) throw new InputValidationException("O id do arquivo deve ser um inteiro positivo.");
        ArquivoMotorista file = repository.buscarPorId(id);
        if (file == null) throw new ResourceNotFoundException("Arquivo não encontrado.");
        return file;
    }

    public Path caminhoPrivado(HttpServletRequest request, ArquivoMotorista file) throws IOException {
        Path root = storageRoot(request.getServletContext());
        Files.createDirectories(root);
        Path realRoot = root.toRealPath();
        ensureOutsideWebapp(realRoot, request.getServletContext());
        Path path = realRoot.resolve(file.getStorageKey().toString()).normalize();
        if (!path.startsWith(realRoot) || !Files.isRegularFile(path, LinkOption.NOFOLLOW_LINKS)) {
            throw new ResourceNotFoundException("Arquivo não encontrado no armazenamento protegido.");
        }
        return path;
    }

    public static String detectMime(byte[] prefix, int length) {
        if (length >= 3 && (prefix[0] & 0xff) == 0xff && (prefix[1] & 0xff) == 0xd8 && (prefix[2] & 0xff) == 0xff)
            return "image/jpeg";
        if (length >= 8 && (prefix[0] & 0xff) == 0x89 && prefix[1] == 'P' && prefix[2] == 'N' && prefix[3] == 'G'
                && prefix[4] == 0x0d && prefix[5] == 0x0a && prefix[6] == 0x1a && prefix[7] == 0x0a)
            return "image/png";
        if (length >= 5 && prefix[0] == '%' && prefix[1] == 'P' && prefix[2] == 'D' && prefix[3] == 'F' && prefix[4] == '-')
            return "application/pdf";
        return null;
    }

    public static String sanitizeFilename(String submitted) {
        String name = submitted == null ? "" : submitted.replace('\\', '/');
        int slash = name.lastIndexOf('/');
        if (slash >= 0) name = name.substring(slash + 1);
        name = name.replaceAll("[\\p{Cntrl}]", "").replaceAll("[\\\"\\\\]", "_").trim();
        if (name.isEmpty() || ".".equals(name) || "..".equals(name)) name = "anexo";
        if (name.length() > 200) name = name.substring(0, 200);
        return name;
    }

    private static Path storageRoot(ServletContext context) {
        String configured = System.getenv("APO2_UPLOAD_DIR");
        if (configured == null || configured.isBlank()) {
            String base = System.getProperty("catalina.base");
            if (base == null || base.isBlank()) base = System.getProperty("java.io.tmpdir");
            configured = Path.of(base, "apo2-uploads").toString();
        }
        return Path.of(configured).toAbsolutePath().normalize();
    }

    private static void ensureOutsideWebapp(Path realRoot, ServletContext context) throws IOException {
        String realWebapp = context.getRealPath("/");
        if (realWebapp != null && !realWebapp.isBlank()) {
            Path webapp = Path.of(realWebapp).toRealPath();
            if (realRoot.startsWith(webapp)) throw new IOException("APO2_UPLOAD_DIR deve ficar fora do webapp implantado.");
        }
    }

    private static MessageDigest sha256() {
        try { return MessageDigest.getInstance("SHA-256"); }
        catch (NoSuchAlgorithmException e) { throw new IllegalStateException("SHA-256 não está disponível.", e); }
    }
}
