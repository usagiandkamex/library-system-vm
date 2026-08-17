import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { AxiosError } from 'axios';
import { AddBookPage } from '../../src/pages/AddBookPage';
import * as bookService from '../../src/services/bookService';

vi.mock('../../src/services/bookService');

function fillForm() {
  fireEvent.change(screen.getByLabelText(/ISBN/), { target: { value: '9784000000101' } });
  fireEvent.change(screen.getByLabelText(/タイトル/), { target: { value: '新しい本' } });
  fireEvent.change(screen.getByLabelText(/著者/), { target: { value: '著者名' } });
  fireEvent.change(screen.getByLabelText(/出版社/), { target: { value: '出版社名' } });
  fireEvent.change(screen.getByLabelText(/出版年/), { target: { value: '2026' } });
}

describe('AddBookPage', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('有効な入力で登録すると成功メッセージを表示する', async () => {
    vi.mocked(bookService.createBook).mockResolvedValue({
      bookId: 101,
      isbn: '9784000000101',
      title: '新しい本',
      author: '著者名',
      publisher: '出版社名',
      publishedYear: 2026,
    });

    render(<AddBookPage />);
    fillForm();
    fireEvent.click(screen.getByRole('button', { name: /登録/ }));

    expect(await screen.findByText(/「新しい本」を登録しました/)).toBeInTheDocument();
  });

  it('ISBN 重複（409）でエラーメッセージを表示する', async () => {
    const error = new AxiosError('conflict');
    error.response = { status: 409 } as never;
    vi.mocked(bookService.createBook).mockRejectedValue(error);

    render(<AddBookPage />);
    fillForm();
    fireEvent.click(screen.getByRole('button', { name: /登録/ }));

    await waitFor(() =>
      expect(screen.getByText(/既に登録されています/)).toBeInTheDocument()
    );
  });
});
