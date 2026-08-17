import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { Layout } from '../../src/components/Layout';
import * as authService from '../../src/services/authService';

vi.mock('../../src/services/authService');

function renderLayout() {
  render(
    <MemoryRouter>
      <Layout>
        <div>本文</div>
      </Layout>
    </MemoryRouter>
  );
}

describe('Layout', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('一般ユーザーには管理者メニューを表示しない', () => {
    vi.mocked(authService.isAdmin).mockReturnValue(false);
    renderLayout();

    expect(screen.getByRole('button', { name: 'ホーム' })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: '蔵書検索' })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: '自分の貸出履歴' })).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: '蔵書追加' })).not.toBeInTheDocument();
    expect(screen.queryByRole('button', { name: '他ユーザーの貸出履歴' })).not.toBeInTheDocument();
  });

  it('管理者には管理者メニューを表示する', () => {
    vi.mocked(authService.isAdmin).mockReturnValue(true);
    renderLayout();

    expect(screen.getByRole('button', { name: '蔵書追加' })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: '他ユーザーの貸出履歴' })).toBeInTheDocument();
  });

  it('ログアウトボタンを表示する', () => {
    vi.mocked(authService.isAdmin).mockReturnValue(false);
    renderLayout();
    expect(screen.getByRole('button', { name: 'ログアウト' })).toBeInTheDocument();
  });
});
