import { useCallback, useEffect, useState } from 'react';
import ConnectionStatus from '../components/ConnectionStatus.jsx';
import { describeApiError, fetchHealth } from '../services/healthService.js';

const dateFormatter = new Intl.DateTimeFormat('pt-BR', {
  dateStyle: 'medium',
  timeStyle: 'short',
});

export default function HealthPage({ onNavigate }) {
  const [phase, setPhase] = useState('loading');
  const [health, setHealth] = useState(null);
  const [error, setError] = useState('');
  const [checkedAt, setCheckedAt] = useState(null);

  const loadHealth = useCallback(async () => {
    setPhase('loading');
    setError('');
    try {
      const result = await fetchHealth();
      setHealth(result);
      setCheckedAt(new Date());
      setPhase('success');
    } catch (requestError) {
      setError(describeApiError(requestError));
      setPhase('error');
    }
  }, []);

  useEffect(() => {
    void loadHealth();
  }, [loadHealth]);

  return (
    <div className="app-shell">
      <header className="topbar">
        <a className="brand" href="./" aria-label="APO2 início">
          <span className="brand-mark" aria-hidden="true">A</span>
          <span>APO2</span>
        </a>
        <div className="topbar-actions">
          <span className="topbar-label">Painel técnico</span>
          {onNavigate && <button className="button-secondary" type="button" onClick={onNavigate}>Voltar às operações</button>}
        </div>
      </header>

      <main className="page-content">
        <section className="intro" aria-labelledby="page-title">
          <p className="eyebrow">Integração inicial</p>
          <h1 id="page-title">Status da API</h1>
          <p className="intro-copy">
            Esta tela consulta o backend Java usando Axios e apresenta a resposta real do serviço.
          </p>
        </section>

        <section className="health-card" aria-labelledby="service-title" aria-live="polite">
          <div className="card-heading">
            <div>
              <p className="eyebrow">Serviço</p>
              <h2 id="service-title">API APO2</h2>
            </div>
            <ConnectionStatus phase={phase} status={health?.status} />
          </div>

          {phase === 'loading' && (
            <p className="feedback feedback--pending">Consultando o endpoint de saúde…</p>
          )}

          {phase === 'success' && (
            <div className="health-details">
              <dl>
                <div>
                  <dt>Identificador retornado</dt>
                  <dd>{health.service || 'Não informado'}</dd>
                </div>
                <div>
                  <dt>Estado retornado</dt>
                  <dd>{health.status || 'Não informado'}</dd>
                </div>
              </dl>
              {checkedAt && (
                <p className="checked-at">Última consulta: {dateFormatter.format(checkedAt)}</p>
              )}
            </div>
          )}

          {phase === 'error' && (
            <p className="feedback feedback--error" role="alert">{error}</p>
          )}

          <div className="card-footer">
            <p>Endpoint: <code>GET api/health</code></p>
            <button type="button" onClick={() => void loadHealth()} disabled={phase === 'loading'}>
              {phase === 'loading' ? 'Consultando…' : 'Consultar novamente'}
            </button>
          </div>
        </section>

        <p className="scope-note">
          Esta tela é diagnóstica: não autentica usuários nem executa operações de negócio.
        </p>
      </main>
    </div>
  );
}
