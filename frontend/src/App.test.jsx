import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import App from './App.jsx';

vi.mock('./services/motoristasService.js', () => ({
  fetchMotoristas: vi.fn(),
  createMotorista: vi.fn(),
  describeMotoristasError: vi.fn((error) => error instanceof Error ? error.message : 'Erro de motoristas'),
}));
vi.mock('./services/solicitacoesService.js', () => ({
  createSolicitacao: vi.fn(),
  fetchSolicitacao: vi.fn(),
  describeSolicitacoesError: vi.fn((error) => error instanceof Error ? error.message : 'Erro de solicitação'),
}));
vi.mock('./services/healthService.js', () => ({
  fetchHealth: vi.fn(),
  describeApiError: vi.fn((error) => error instanceof Error ? error.message : 'Erro de saúde'),
}));

import { fetchHealth } from './services/healthService.js';
import { createMotorista, fetchMotoristas } from './services/motoristasService.js';
import { createSolicitacao, fetchSolicitacao } from './services/solicitacoesService.js';

const motorista = { id: 17, nome: 'Ana Silva', cpf: '123.456.789-00' };
const solicitacao = {
  id: 82,
  motoristaId: 17,
  motoristaNome: 'Ana Silva',
  finalidade: 'Entrega no depósito',
  status: 'SOLICITADA',
  criadaEm: '2026-12-05T20:00:00',
};

afterEach(() => cleanup());

beforeEach(() => {
  fetchMotoristas.mockReset().mockResolvedValue([motorista]);
  createMotorista.mockReset();
  createSolicitacao.mockReset();
  fetchSolicitacao.mockReset();
  fetchHealth.mockReset().mockResolvedValue({ service: 'apo2-api', status: 'UP' });
});

describe('App — fluxos de motoristas e solicitações', () => {
  it('lista motoristas recebidos do serviço', async () => {
    render(<App />);

    expect(await screen.findByText('Ana Silva')).toBeTruthy();
    expect(screen.getByText('CPF: 123.456.789-00')).toBeTruthy();
    expect(fetchMotoristas).toHaveBeenCalledTimes(1);
  });

  it('cadastra motorista com nome e CPF e atualiza a lista', async () => {
    createMotorista.mockResolvedValue({ id: 18, nome: 'Bruno Costa', cpf: '98765432100' });
    render(<App />);

    fireEvent.change(screen.getByLabelText('Nome'), { target: { value: 'Bruno Costa' } });
    fireEvent.change(screen.getByLabelText('CPF'), { target: { value: '98765432100' } });
    fireEvent.click(screen.getByRole('button', { name: 'Cadastrar motorista' }));

    expect(await screen.findByRole('status')).toBeTruthy();
    expect(createMotorista).toHaveBeenCalledWith({ nome: 'Bruno Costa', cpf: '98765432100' });
    expect(screen.getByText('Bruno Costa')).toBeTruthy();
  });

  it('envia finalidade para o motorista selecionado e informa que aguarda avaliação', async () => {
    createSolicitacao.mockResolvedValue(solicitacao);
    render(<App />);

    fireEvent.change(await screen.findByLabelText('Motorista'), { target: { value: '17' } });
    fireEvent.change(screen.getByLabelText('Finalidade'), { target: { value: 'Entrega no depósito' } });
    fireEvent.click(screen.getByRole('button', { name: 'Enviar solicitação' }));

    expect(await screen.findByText('82')).toBeTruthy();
    expect(screen.getAllByText('SOLICITADA').length).toBeGreaterThan(0);
    expect(screen.getAllByText(/aguardando avaliação/i).length).toBeGreaterThan(0);
    expect(createSolicitacao).toHaveBeenCalledWith({ motoristaId: 17, finalidade: 'Entrega no depósito' });
  });

  it('consulta a API pelo ID informado e exibe os dados retornados', async () => {
    fetchSolicitacao.mockResolvedValue(solicitacao);
    render(<App />);

    fireEvent.change(screen.getByLabelText('ID da solicitação'), { target: { value: '82' } });
    fireEvent.click(screen.getByRole('button', { name: 'Consultar pelo ID' }));

    expect(await screen.findByText('Entrega no depósito')).toBeTruthy();
    expect(fetchSolicitacao).toHaveBeenCalledWith('82');
  });

  it('mantém a página de saúde disponível pela navegação', async () => {
    render(<App />);
    fireEvent.click(screen.getByRole('button', { name: 'Status da API' }));

    expect(await screen.findByText('Operacional')).toBeTruthy();
    expect(screen.getByText('apo2-api')).toBeTruthy();
    expect(fetchHealth).toHaveBeenCalledTimes(1);
    fireEvent.click(screen.getByRole('button', { name: 'Voltar às operações' }));
    expect(await screen.findByRole('heading', { name: 'Motoristas e solicitações' })).toBeTruthy();
  });
});
