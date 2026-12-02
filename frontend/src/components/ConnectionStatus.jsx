export default function ConnectionStatus({ phase, status }) {
  if (phase === 'loading') {
    return <span className="status-pill status-pill--pending" role="status">Verificando API</span>;
  }

  if (phase === 'error') {
    return <span className="status-pill status-pill--error" role="status">Indisponível</span>;
  }

  if (status === 'UP') {
    return <span className="status-pill status-pill--success" role="status">Operacional</span>;
  }

  return <span className="status-pill status-pill--error" role="status">Estado inesperado</span>;
}
