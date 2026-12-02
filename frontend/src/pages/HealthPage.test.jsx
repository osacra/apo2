import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import HealthPage from './HealthPage.jsx';

vi.mock('../services/healthService.js', () => ({
  fetchHealth: vi.fn(),
  describeApiError: vi.fn((error) => error instanceof Error ? error.message : 'Erro de teste'),
}));

import { describeApiError, fetchHealth } from '../services/healthService.js';

afterEach(() => cleanup());

beforeEach(() => {
  fetchHealth.mockReset();
  describeApiError.mockClear();
});

describe('HealthPage', () => {
  it('exibe os dados retornados pelo serviço', async () => {
    fetchHealth.mockResolvedValue({ service: 'apo2-api', status: 'UP' });

    render(<HealthPage />);

    expect(await screen.findByText('Operacional')).toBeTruthy();
    expect(screen.getByText('apo2-api')).toBeTruthy();
    expect(screen.getByText('UP')).toBeTruthy();
    expect(fetchHealth).toHaveBeenCalledTimes(1);
  });

  it('apresenta erro e permite uma nova consulta', async () => {
    fetchHealth
      .mockRejectedValueOnce(new Error('Backend indisponível'))
      .mockResolvedValueOnce({ service: 'apo2-api', status: 'UP' });

    render(<HealthPage />);

    const alert = await screen.findByRole('alert');
    expect(alert.textContent).toContain('Backend indisponível');
    fireEvent.click(screen.getByRole('button', { name: 'Consultar novamente' }));

    expect(await screen.findByText('Operacional')).toBeTruthy();
    expect(fetchHealth).toHaveBeenCalledTimes(2);
  });
});
