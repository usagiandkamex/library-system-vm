import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { MyReservationsPage } from '../../src/pages/MyReservationsPage';
import * as reservationService from '../../src/services/reservationService';
import type { ReservationListResponse } from '../../src/types';

vi.mock('../../src/services/reservationService');

const sample: ReservationListResponse = {
  totalCount: 2,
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
    {
      reservationId: 2,
      userId: 2,
      username: 'user01',
      collectionId: 2,
      bookId: 3,
      title: '坊っちゃん',
      libraryId: 1,
      libraryName: '中央図書館',
      reservedAt: '2026-07-20',
      status: 'COMPLETED',
    },
  ],
};

describe('MyReservationsPage', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    vi.mocked(reservationService.getMyReservations).mockResolvedValue(sample);
  });

  it('自身の予約を表示する', async () => {
    render(<MyReservationsPage />);
    expect(await screen.findByText('吾輩は猫である')).toBeInTheDocument();
    expect(screen.getByText('予約中')).toBeInTheDocument();
    expect(screen.getByText('完了')).toBeInTheDocument();
  });

  it('アクティブな予約はキャンセルでき、状態が更新される', async () => {
    vi.mocked(reservationService.cancelReservation).mockResolvedValue();
    render(<MyReservationsPage />);
    await screen.findByText('吾輩は猫である');

    const cancelButtons = screen.getAllByRole('button', { name: 'キャンセル' });
    // 1件目(PENDING)は有効、2件目(COMPLETED)は無効
    expect(cancelButtons[0]).toBeEnabled();
    expect(cancelButtons[1]).toBeDisabled();

    fireEvent.click(cancelButtons[0]);
    await waitFor(() => expect(reservationService.cancelReservation).toHaveBeenCalledWith(1));
    expect(await screen.findByText('キャンセル済')).toBeInTheDocument();
  });

  it('予約が0件の場合はメッセージを表示する', async () => {
    vi.mocked(reservationService.getMyReservations).mockResolvedValue({
      totalCount: 0,
      reservations: [],
    });
    render(<MyReservationsPage />);
    expect(await screen.findByText(/予約がありません/)).toBeInTheDocument();
  });
});
