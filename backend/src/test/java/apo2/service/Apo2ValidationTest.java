package apo2.service;

/** Teste executável com -ea; não usa banco nem dependências de teste externas. */
public final class Apo2ValidationTest {
    private Apo2ValidationTest() {}

    public static void main(String[] args) {
        assert "12345678901".equals(MotoristaService.normalizarEValidarCpf("123.456.789-01"));
        assert "00000000000".equals(MotoristaService.normalizarEValidarCpf("00000000000"));
        assert "Nome válido".equals(MotoristaService.validarNome("  Nome válido  "));
        assert "N".repeat(160).equals(MotoristaService.validarNome("N".repeat(160)));
        assert "Finalidade válida".equals(SolicitacaoLiberacaoService.validarFinalidade(" Finalidade válida "));
        assert "😀😀😀".equals(SolicitacaoLiberacaoService.validarFinalidade("😀😀😀"));

        String passwordHash = PasswordHasher.hash("Senha@Valida-2026");
        assert passwordHash.startsWith("pbkdf2-sha256$210000$");
        assert PasswordHasher.verify("Senha@Valida-2026", passwordHash);
        assert !PasswordHasher.verify("senha-incorreta", passwordHash);
        assert !PasswordHasher.verify("Senha@Valida-2026", "valor-inválido");
        assert !passwordHash.equals(PasswordHasher.hash("Senha@Valida-2026"));

        assert "application/pdf".equals(ArquivoMotoristaService.detectMime(
                new byte[] { '%', 'P', 'D', 'F', '-' }, 5));
        assert "image/jpeg".equals(ArquivoMotoristaService.detectMime(
                new byte[] { (byte) 0xff, (byte) 0xd8, (byte) 0xff }, 3));
        assert "image/png".equals(ArquivoMotoristaService.detectMime(
                new byte[] { (byte) 0x89, 'P', 'N', 'G', 0x0d, 0x0a, 0x1a, 0x0a }, 8));
        assert ArquivoMotoristaService.detectMime(new byte[] { 't', 'e', 'x', 't' }, 4) == null;
        assert "secret.pdf".equals(ArquivoMotoristaService.sanitizeFilename("../../secret\r\n.pdf"));

        expectInvalid(() -> MotoristaService.normalizarEValidarCpf("1234567890"));
        expectInvalid(() -> MotoristaService.normalizarEValidarCpf("123456789012"));
        expectInvalid(() -> MotoristaService.normalizarEValidarCpf("abc12345678901"));
        expectInvalid(() -> MotoristaService.validarNome("  "));
        expectInvalid(() -> MotoristaService.validarNome("N".repeat(161)));
        expectInvalid(() -> SolicitacaoLiberacaoService.validarFinalidade("ab"));
        expectInvalid(() -> SolicitacaoLiberacaoService.validarFinalidade("😀😀"));
        expectInvalid(() -> SolicitacaoLiberacaoService.validarFinalidade("   "));
        System.out.println("apo2_validation=passed");
    }

    private static void expectInvalid(Runnable action) {
        try {
            action.run();
            throw new AssertionError("Esperava InputValidationException");
        } catch (InputValidationException expected) {
            // Esperado.
        }
    }
}
