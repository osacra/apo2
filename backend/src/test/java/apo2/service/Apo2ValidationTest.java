package apo2.service;

/** Teste executável com -ea; não usa banco nem dependências de teste externas. */
public final class Apo2ValidationTest {
    private Apo2ValidationTest() {}

    public static void main(String[] args) {
        assert "12345678901".equals(MotoristaService.normalizarEValidarCpf("123.456.789-01"));
        assert "00000000000".equals(MotoristaService.normalizarEValidarCpf("00000000000"));
        assert "Nome válido".equals(MotoristaService.validarNome("  Nome válido  "));
        assert "N".repeat(500).equals(MotoristaService.validarNome("N".repeat(500)));
        assert "Finalidade válida".equals(SolicitacaoLiberacaoService.validarFinalidade(" Finalidade válida "));
        assert "😀😀😀".equals(SolicitacaoLiberacaoService.validarFinalidade("😀😀😀"));

        expectInvalid(() -> MotoristaService.normalizarEValidarCpf("1234567890"));
        expectInvalid(() -> MotoristaService.normalizarEValidarCpf("123456789012"));
        expectInvalid(() -> MotoristaService.normalizarEValidarCpf("abc12345678901"));
        expectInvalid(() -> MotoristaService.validarNome("  "));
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
