package apo2.service;

import apo2.model.Usuario;
import apo2.repository.UsuarioRepository;
import java.sql.SQLException;
import java.util.Locale;
import java.util.Objects;
import java.util.regex.Pattern;

/** Caso de uso de login, isolado do ciclo de sessão HTTP. */
public final class AuthService {
    private static final Pattern EMAIL = Pattern.compile("^[^\\s@]{1,128}@[^\\s@]{1,190}$");
    private final UsuarioRepository repository;

    public AuthService() { this(new UsuarioRepository()); }

    public AuthService(UsuarioRepository repository) { this.repository = Objects.requireNonNull(repository); }

    public Usuario autenticar(String email, String senha) throws SQLException {
        String normalized = email == null ? "" : email.trim().toLowerCase(Locale.ROOT);
        if (!EMAIL.matcher(normalized).matches() || senha == null || senha.isEmpty() || senha.length() > 1024) {
            throw new InputValidationException("Informe um e-mail válido e uma senha.");
        }
        Usuario usuario = repository.buscarPorEmail(normalized);
        if (usuario == null || !usuario.isAtivo() || !PasswordHasher.verify(senha, usuario.getSenhaHash())) {
            return null;
        }
        return usuario;
    }
}
