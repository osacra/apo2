import axios from 'axios';

const api = axios.create({
  timeout: 10000,
  headers: { Accept: 'application/json' },
});

function unwrapSolicitacao(payload) {
  if (payload?.status !== true || !payload.data || typeof payload.data !== 'object' || Array.isArray(payload.data)) {
    throw new Error('A API retornou uma resposta inesperada para a solicitação.');
  }
  if (payload.data.id === undefined || payload.data.id === null) {
    throw new Error('A API não retornou o identificador da solicitação.');
  }
  if (payload.data.status !== 'SOLICITADA') {
    throw new Error('A API retornou um estado de solicitação inesperado.');
  }
  return payload.data;
}

export async function createSolicitacao(solicitacao) {
  const response = await api.post('api/solicitacoes-liberacao', solicitacao);
  return unwrapSolicitacao(response.data);
}

export async function fetchSolicitacao(id) {
  const response = await api.get(`api/solicitacoes-liberacao/${encodeURIComponent(id)}`);
  return unwrapSolicitacao(response.data);
}

export function describeSolicitacoesError(error) {
  if (axios.isAxiosError(error)) {
    if (error.response) {
      return `Não foi possível concluir a operação com a solicitação (HTTP ${error.response.status}).`;
    }
    if (error.code === 'ECONNABORTED') {
      return 'A operação com a solicitação excedeu o tempo limite.';
    }
    return 'Não foi possível conectar à API de solicitações. Verifique se o backend está disponível.';
  }
  return error instanceof Error ? error.message : 'Ocorreu um erro inesperado ao acessar a solicitação.';
}
