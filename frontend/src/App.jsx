import { useCallback, useEffect, useState } from 'react';
import HealthPage from './pages/HealthPage.jsx';
import {
  createMotorista,
  describeMotoristasError,
  fetchMotoristas,
} from './services/motoristasService.js';
import {
  createSolicitacao,
  describeSolicitacoesError,
  fetchSolicitacao,
} from './services/solicitacoesService.js';

function SolicitationDetails({ solicitacao }) {
  if (!solicitacao) return null;

  return (
    <div className="result-panel" aria-live="polite">
      <p className="eyebrow">Solicitação registrada</p>
      <dl>
        <div><dt>ID da solicitação</dt><dd>{solicitacao.id}</dd></div>
        <div><dt>Estado</dt><dd>{solicitacao.status || 'SOLICITADA'}</dd></div>
        <div><dt>Motorista</dt><dd>{solicitacao.motoristaNome || 'Não informado'}</dd></div>
        <div><dt>Finalidade</dt><dd>{solicitacao.finalidade || 'Não informada'}</dd></div>
      </dl>
      <p className="feedback feedback--pending">
        Solicitação recebida e aguardando avaliação. O envio não significa aprovação nem reprovação.
      </p>
    </div>
  );
}

function OperationsPage({ onShowHealth }) {
  const [motoristas, setMotoristas] = useState([]);
  const [motoristasPhase, setMotoristasPhase] = useState('loading');
  const [motoristasError, setMotoristasError] = useState('');
  const [nome, setNome] = useState('');
  const [cpf, setCpf] = useState('');
  const [driverPhase, setDriverPhase] = useState('idle');
  const [driverMessage, setDriverMessage] = useState('');
  const [driverError, setDriverError] = useState('');
  const [motoristaId, setMotoristaId] = useState('');
  const [finalidade, setFinalidade] = useState('');
  const [requestPhase, setRequestPhase] = useState('idle');
  const [requestError, setRequestError] = useState('');
  const [createdRequest, setCreatedRequest] = useState(null);
  const [lookupId, setLookupId] = useState('');
  const [lookupPhase, setLookupPhase] = useState('idle');
  const [lookupError, setLookupError] = useState('');
  const [lookedUpRequest, setLookedUpRequest] = useState(null);

  const loadMotoristas = useCallback(async () => {
    setMotoristasPhase('loading');
    setMotoristasError('');
    try {
      const data = await fetchMotoristas();
      setMotoristas(data);
      setMotoristasPhase('success');
    } catch (error) {
      setMotoristasError(describeMotoristasError(error));
      setMotoristasPhase('error');
    }
  }, []);

  useEffect(() => {
    void loadMotoristas();
  }, [loadMotoristas]);

  async function handleCreateMotorista(event) {
    event.preventDefault();
    setDriverPhase('loading');
    setDriverError('');
    setDriverMessage('');
    try {
      const motorista = await createMotorista({ nome: nome.trim(), cpf: cpf.trim() });
      setMotoristas((current) => [...current, motorista]);
      setNome('');
      setCpf('');
      setDriverMessage(`Motorista ${motorista.nome || ''} cadastrado com sucesso.`.trim());
      setDriverPhase('success');
    } catch (error) {
      setDriverError(describeMotoristasError(error));
      setDriverPhase('error');
    }
  }

  async function handleCreateSolicitacao(event) {
    event.preventDefault();
    setRequestPhase('loading');
    setRequestError('');
    setCreatedRequest(null);
    try {
      const solicitacao = await createSolicitacao({
        motoristaId: Number(motoristaId),
        finalidade: finalidade.trim(),
      });
      setCreatedRequest(solicitacao);
      setFinalidade('');
      setRequestPhase('success');
    } catch (error) {
      setRequestError(describeSolicitacoesError(error));
      setRequestPhase('error');
    }
  }

  async function handleLookup(event) {
    event.preventDefault();
    setLookupPhase('loading');
    setLookupError('');
    setLookedUpRequest(null);
    try {
      const solicitacao = await fetchSolicitacao(lookupId.trim());
      setLookedUpRequest(solicitacao);
      setLookupPhase('success');
    } catch (error) {
      setLookupError(describeSolicitacoesError(error));
      setLookupPhase('error');
    }
  }

  return (
    <div className="app-shell">
      <header className="topbar">
        <a className="brand" href="./" aria-label="APO2 início">
          <span className="brand-mark" aria-hidden="true">A</span>
          <span>APO2</span>
        </a>
        <div className="topbar-actions">
          <span className="topbar-label">Operações</span>
          <button className="button-secondary" type="button" onClick={onShowHealth}>Status da API</button>
        </div>
      </header>

      <main className="page-content operations-content">
        <section className="intro" aria-labelledby="page-title">
          <p className="eyebrow">Gestão de acesso</p>
          <h1 id="page-title">Motoristas e solicitações</h1>
          <p className="intro-copy">
            Cadastre motoristas, registre uma finalidade de acesso e consulte solicitações pelo identificador.
          </p>
        </section>

        <section className="health-card section-card" aria-labelledby="drivers-title">
          <div className="card-heading"><div><p className="eyebrow">Cadastro</p><h2 id="drivers-title">Motoristas</h2></div></div>
          <div className="driver-list" aria-live="polite">
            {motoristasPhase === 'loading' && <p className="feedback feedback--pending">Carregando motoristas…</p>}
            {motoristasPhase === 'error' && <p className="feedback feedback--error" role="alert">{motoristasError}</p>}
            {motoristasPhase === 'success' && motoristas.length === 0 && <p className="empty-state">Ainda não há motoristas cadastrados.</p>}
            {motoristasPhase === 'success' && motoristas.length > 0 && (
              <ul className="driver-list-items">
                {motoristas.map((motorista) => (
                  <li key={motorista.id}><strong>{motorista.nome}</strong><span>CPF: {motorista.cpf}</span><span>ID: {motorista.id}</span></li>
                ))}
              </ul>
            )}
          </div>
          <div className="card-footer">
            <p>Endpoint: <code>GET api/motoristas</code></p>
            <button type="button" onClick={() => void loadMotoristas()} disabled={motoristasPhase === 'loading'}>
              {motoristasPhase === 'loading' ? 'Carregando…' : 'Atualizar lista'}
            </button>
          </div>
        </section>

        <section className="health-card section-card" aria-labelledby="driver-form-title">
          <div className="card-heading"><div><p className="eyebrow">Novo registro</p><h2 id="driver-form-title">Cadastrar motorista</h2></div></div>
          <form className="form-grid" onSubmit={handleCreateMotorista}>
            <div className="field"><label htmlFor="driver-name">Nome</label><input id="driver-name" name="nome" value={nome} onChange={(event) => setNome(event.target.value)} autoComplete="name" required /></div>
            <div className="field"><label htmlFor="driver-cpf">CPF</label><input id="driver-cpf" name="cpf" value={cpf} onChange={(event) => setCpf(event.target.value)} inputMode="text" autoComplete="off" required /></div>
            {driverError && <p className="feedback feedback--error form-feedback" role="alert">{driverError}</p>}
            {driverMessage && <p className="feedback feedback--success form-feedback" role="status">{driverMessage}</p>}
            <div className="form-actions"><p>O backend valida os dados enviados.</p><button type="submit" disabled={driverPhase === 'loading' || !nome.trim() || !cpf.trim()}>{driverPhase === 'loading' ? 'Cadastrando…' : 'Cadastrar motorista'}</button></div>
          </form>
        </section>

        <section className="health-card section-card" aria-labelledby="request-form-title">
          <div className="card-heading"><div><p className="eyebrow">Pedido de acesso</p><h2 id="request-form-title">Solicitar liberação</h2></div></div>
          <form className="form-grid" onSubmit={handleCreateSolicitacao}>
            <div className="field"><label htmlFor="request-driver">Motorista</label>
              <select id="request-driver" name="motoristaId" value={motoristaId} onChange={(event) => setMotoristaId(event.target.value)} required disabled={motoristasPhase !== 'success' || motoristas.length === 0}>
                <option value="">Selecione um motorista</option>
                {motoristas.map((motorista) => <option key={motorista.id} value={motorista.id}>{motorista.nome} — CPF {motorista.cpf}</option>)}
              </select>
              {motoristasPhase === 'success' && motoristas.length === 0 && <span className="field-hint">Cadastre um motorista antes de enviar uma solicitação.</span>}
            </div>
            <div className="field"><label htmlFor="request-purpose">Finalidade</label><textarea id="request-purpose" name="finalidade" rows="3" value={finalidade} onChange={(event) => setFinalidade(event.target.value)} required /></div>
            {requestError && <p className="feedback feedback--error form-feedback" role="alert">{requestError}</p>}
            <div className="form-actions"><p>O envio registra um pedido; não concede acesso nem decide o resultado da avaliação.</p><button type="submit" disabled={requestPhase === 'loading' || motoristasPhase !== 'success' || motoristas.length === 0 || !motoristaId || !finalidade.trim()}>{requestPhase === 'loading' ? 'Enviando…' : 'Enviar solicitação'}</button></div>
          </form>
          <SolicitationDetails solicitacao={createdRequest} />
          {requestPhase === 'success' && <p className="feedback feedback--success" role="status">Solicitação recebida e aguardando avaliação.</p>}
        </section>

        <section className="health-card section-card" aria-labelledby="lookup-title">
          <div className="card-heading"><div><p className="eyebrow">Consulta</p><h2 id="lookup-title">Consultar solicitação</h2></div></div>
          <form className="lookup-form" onSubmit={handleLookup}>
            <div className="field"><label htmlFor="lookup-id">ID da solicitação</label><input id="lookup-id" name="id" value={lookupId} onChange={(event) => setLookupId(event.target.value)} required /></div>
            <button type="submit" disabled={lookupPhase === 'loading' || !lookupId.trim()}>{lookupPhase === 'loading' ? 'Consultando…' : 'Consultar pelo ID'}</button>
          </form>
          {lookupError && <p className="feedback feedback--error" role="alert">{lookupError}</p>}
          {lookedUpRequest && <SolicitationDetails solicitacao={lookedUpRequest} />}
          <p className="endpoint-note">Endpoint: <code>GET api/solicitacoes-liberacao/{'{id}'}</code></p>
        </section>

        <p className="scope-note">Esta interface não autoriza o negócio nem decide aprovações. A solicitação é recebida com estado <strong>SOLICITADA</strong> e aguarda avaliação.</p>
      </main>
    </div>
  );
}

export default function App() {
  const [showHealth, setShowHealth] = useState(false);
  return showHealth
    ? <HealthPage onNavigate={() => setShowHealth(false)} />
    : <OperationsPage onShowHealth={() => setShowHealth(true)} />;
}
