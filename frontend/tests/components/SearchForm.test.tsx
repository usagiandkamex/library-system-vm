import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { SearchForm } from '../../src/components/SearchForm';

describe('SearchForm', () => {
  it('キーワード入力フィールドが表示される', () => {
    render(<SearchForm onSearch={vi.fn()} isLoading={false} />);
    expect(screen.getByPlaceholderText(/キーワードを入力/)).toBeInTheDocument();
  });

  it('検索ボタンが表示される', () => {
    render(<SearchForm onSearch={vi.fn()} isLoading={false} />);
    expect(screen.getByRole('button', { name: /検索/ })).toBeInTheDocument();
  });

  it('キーワードを入力して検索ボタンをクリックすると onSearch が呼ばれる', () => {
    const onSearch = vi.fn();
    render(<SearchForm onSearch={onSearch} isLoading={false} />);

    fireEvent.change(screen.getByPlaceholderText(/キーワードを入力/), {
      target: { value: '夏目漱石' },
    });
    fireEvent.click(screen.getByRole('button', { name: /検索/ }));

    expect(onSearch).toHaveBeenCalledWith('夏目漱石');
  });

  it('空のキーワードで検索ボタンをクリックしても onSearch は呼ばれない', () => {
    const onSearch = vi.fn();
    render(<SearchForm onSearch={onSearch} isLoading={false} />);
    fireEvent.click(screen.getByRole('button', { name: /検索/ }));
    expect(onSearch).not.toHaveBeenCalled();
  });

  it('isLoading=true の場合は検索ボタンが無効化される', () => {
    render(<SearchForm onSearch={vi.fn()} isLoading={true} />);
    expect(screen.getByRole('button', { name: /検索/ })).toBeDisabled();
  });
});
