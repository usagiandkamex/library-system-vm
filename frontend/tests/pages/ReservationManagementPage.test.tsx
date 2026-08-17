import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { ReservationManagementPage } from '../../src/pages/ReservationManagementPage';
import * as reservationService from '../../src/services/reservationService';
import type { ReservationListResponse } from '../../src/types';

vi.mock('../../src/services/reservationService');

const all: ReservationListResponse = {
  totalCount: 1,
  reservations: [
    {
      reservationId: 1,
      userId: 2,
      username: 'user01',
      collectionId: 1,
      bookId: 1,
      title: '吾輩は猫である',
      libraryId: 1,
      libraryName: '中央図書館',
      reservedAt: '2026-08-10',
      status: 'PENDING',
    },
  ],
};

describe('ReservationManagementPage', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    vi.mocked(reservationService.getAllReservations).mockResolvedValue(all);
  });

  it('全予約を利用者名とともに表示する', async () => {
    render(<ReservationManagementPage />);
    expect(await screen.findByText('吾輩は猫である')).toBeInTheDocument();
    expect(screen.getByText('user01')).toBeInTheDocument();
  });

  it('状態を変更すると updateReservationStatus が呼ばれる', async () => {
    vi.mocked(reservationService.updateReservationStatus).mockResolvedValue({
      ...all.reservations[0],
      status: 'READY',
    });
    render(<ReservationManagementPage />);
    await screen.findByText('吾輩は猫である');

    const combo = screen.getByRole('combobox');
    fireEvent.mouseDown(combo);
    const option = await screen.findByRole('option', { name: '貸出準備完了' });
    fireEvent.click(option);

    await waitFor(() =>
      expect(reservationService.updateReservationStatus).toHaveBeenCalledWith(1, 'READY')
    );
  });
});
