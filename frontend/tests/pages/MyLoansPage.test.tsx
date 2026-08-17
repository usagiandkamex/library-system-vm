import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, waitFor } from '@testing-library/react';
import { MyLoansPage } from '../../src/pages/MyLoansPage';
import * as loanService from '../../src/services/loanService';
import type { LoanListResponse } from '../../src/types';

vi.mock('../../src/services/loanService');

const sample: LoanListResponse = {
  totalCount: 2,
  loans: [
    {
      loanId: 1,
      bookId: 1,
      title: '吾輩は猫である',
      libraryId: 1,
      libraryName: '中央図書館',
      borrowedAt: '2026-08-05',
      dueDate: '2026-08-19',
      returnedAt: null,
      status: 'BORROWED',
    },
    {
      loanId: 2,
      bookId: 3,
      title: '坊っちゃん',
      libraryId: 1,
      libraryName: '中央図書館',
      borrowedAt: '2026-06-01',
      dueDate: '2026-06-15',
      returnedAt: '2026-06-10',
      status: 'RETURNED',
    },
  ],
};

describe('MyLoansPage', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('自身の貸出履歴を表示する', async () => {
    vi.mocked(loanService.getMyLoans).mockResolvedValue(sample);
    render(<MyLoansPage />);

    expect(await screen.findByText('吾輩は猫である')).toBeInTheDocument();
    expect(screen.getByText('坊っちゃん')).toBeInTheDocument();
    expect(screen.getByText('貸出中')).toBeInTheDocument();
    expect(screen.getByText('返却済')).toBeInTheDocument();
  });

  it('履歴が0件の場合はメッセージを表示する', async () => {
    vi.mocked(loanService.getMyLoans).mockResolvedValue({ totalCount: 0, loans: [] });
    render(<MyLoansPage />);

    expect(await screen.findByText(/貸出履歴がありません/)).toBeInTheDocument();
  });

  it('取得失敗時はエラーを表示する', async () => {
    vi.mocked(loanService.getMyLoans).mockRejectedValue(new Error('failure'));
    render(<MyLoansPage />);

    await waitFor(() =>
      expect(screen.getByText(/貸出履歴の取得に失敗しました/)).toBeInTheDocument()
    );
  });
});
