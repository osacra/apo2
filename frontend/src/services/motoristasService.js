import axios from 'axios';

const api = axios.create({
  timeout: 10000,
  headers: { Accept: 'application/json' },
});

function unwrapEnvelope(payload) {
  if (payload?.status !== true || !payload.data || typeof payload.data !== 'object') {
    throw new Error('A API retornou uma resposta inesperada para motoristas.');
  }
  return payload.data;
}

export async function fetchMotoristas() {
  const response = await api.get('api/motoristas');
  const data = unwrapEnvelope(response.data);
  if (!Array.isArray(data)) {
    throw new Error('A API retornou uma lista de motoristas inválida.');
  }
  return data;
}

export async function createMotorista(motorista) {
  const response = await api.post('api/motoristas', motorista);
  const data = unwrapEnvelope(response.data);
  if (Array.isArray(data) || data.id === undefined || data.id === null) {
    throw new Error('A API não retornou os dados do motorista cadastrado.');
  }
  return data;
}

export function describeMotoristasError(error) {
  if (axios.isAxiosError(error)) {
    if (error.response) {
      return `Não foi possível concluir a operação com motoristas (HTTP ${error.response.status}).`;
    }
    if (error.code === 'ECONNABORTED') {
      return 'A operação com motoristas excedeu o tempo limite.';
    }
    return 'Não foi possível conectar à API de motoristas. Verifique se o backend está disponível.';
  }
  return error instanceof Error ? error.message : 'Ocorreu um erro inesperado ao acessar motoristas.';
}
