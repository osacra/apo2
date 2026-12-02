import axios from 'axios';

const api = axios.create({
  timeout: 10000,
  headers: { Accept: 'application/json' },
});

export async function fetchHealth() {
  // URL relativa preserva o context path /apo2 no WAR e funciona com o proxy Vite.
  const response = await api.get('api/health');
  const payload = response.data;

  if (payload?.status !== true || !payload.data || typeof payload.data !== 'object') {
    throw new Error('A API retornou um envelope JSON inesperado.');
  }

  return payload.data;
}

export function describeApiError(error) {
  if (axios.isAxiosError(error)) {
    if (error.response) {
      return `A API respondeu com HTTP ${error.response.status}.`;
    }
    if (error.code === 'ECONNABORTED') {
      return 'A consulta à API excedeu o tempo limite.';
    }
    return 'Não foi possível conectar à API. Verifique se o backend está disponível.';
  }

  return error instanceof Error ? error.message : 'Ocorreu um erro inesperado ao consultar a API.';
}
