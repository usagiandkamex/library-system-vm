import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { UserLoansPage } from '../../src/pages/UserLoansPage';
import * as loanService from '../../src/services/loanService';
import type { LoanListResponse, UserListResponse } from '../../src/types';

vi.mock('../../src/services/loanService');

const users: UserListResponse = {
  users: [
    { userId: 2, username: 'user01', role: 'USER' },
    { userId: 3, username: 'user02', role: 'USER' },
  ],
};

const loans: LoanListResponse = {
  totalCount: 1,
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
  ],
};

describe('UserLoansPage', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    vi.mocked(loanService.getUsers).mockResolvedValue(users);
    vi.mocked(loanService.getUserLoans).mockResolvedValue(loans);
  });

  it('利用者一覧を選択肢として表示する', async () => {
    render(<UserLoansPage />);
    expect(await screen.findByLabelText(/利用者を選択/)).toBeInTheDocument();
  });

  it('利用者を選択するとその貸出履歴を表示する', async () => {
    render(<UserLoansPage />);

    const select = await screen.findByLabelText(/利用者を選択/);
    fireEvent.mouseDown(select);
    const option = await screen.findByRole('option', { name: /user01/ });
    fireEvent.click(option);

    await waitFor(() => expect(loanService.getUserLoans).toHaveBeenCalledWith(2));
    expect(await screen.findByText('吾輩は猫である')).toBeInTheDocument();
  });
});
