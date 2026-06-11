import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { LoginForm } from '../../src/components/LoginForm';

describe('LoginForm', () => {
  it('ユーザー名・パスワード入力フィールドが表示される', () => {
    render(<LoginForm onLogin={vi.fn()} isLoading={false} error={null} />);
    expect(screen.getByLabelText(/ユーザー名/)).toBeInTheDocument();
    expect(screen.getByLabelText(/パスワード/)).toBeInTheDocument();
  });

  it('ログインボタンが表示される', () => {
    render(<LoginForm onLogin={vi.fn()} isLoading={false} error={null} />);
    expect(screen.getByRole('button', { name: /ログイン/ })).toBeInTheDocument();
  });

  it('ユーザー名とパスワードを入力してログインボタンをクリックすると onLogin が呼ばれる', async () => {
    const onLogin = vi.fn();
    render(<LoginForm onLogin={onLogin} isLoading={false} error={null} />);

    fireEvent.change(screen.getByLabelText(/ユーザー名/), { target: { value: 'user01' } });
    fireEvent.change(screen.getByLabelText(/パスワード/), { target: { value: 'Password@123' } });
    fireEvent.click(screen.getByRole('button', { name: /ログイン/ }));

    await waitFor(() => expect(onLogin).toHaveBeenCalledWith('user01', 'Password@123'));
  });

  it('error props が渡されると統一エラーメッセージを表示する', () => {
    render(
      <LoginForm
        onLogin={vi.fn()}
        isLoading={false}
        error="ユーザー名またはパスワードが正しくありません"
      />
    );
    expect(
      screen.getByText('ユーザー名またはパスワードが正しくありません')
    ).toBeInTheDocument();
  });

  it('isLoading=true の場合はログインボタンが無効化される', () => {
    render(<LoginForm onLogin={vi.fn()} isLoading={true} error={null} />);
    expect(screen.getByRole('button', { name: /ログイン/ })).toBeDisabled();
  });
});
