import { describe, it, expect, vi } from 'vitest';
import { render, screen } from '@testing-library/react';
import { BookList } from '../../src/components/BookList';
import type { BookSummary } from '../../src/types';

const sampleBooks: BookSummary[] = [
  {
    bookId: 1,
    title: '吾輩は猫である',
    author: '夏目漱石',
    publisher: '岩波書店',
    publishedYear: 1905,
    libraries: [{ libraryId: 1, libraryName: '中央図書館', isAvailable: true }],
  },
  {
    bookId: 2,
    title: '坊っちゃん',
    author: '夏目漱石',
    publisher: '岩波書店',
    publishedYear: 1906,
    libraries: [{ libraryId: 2, libraryName: '北図書館', isAvailable: false }],
  },
];

describe('BookList', () => {
  it('書籍一覧を表示する', () => {
    render(<BookList books={sampleBooks} onSelect={vi.fn()} />);
    expect(screen.getByText('吾輩は猫である')).toBeInTheDocument();
    expect(screen.getByText('坊っちゃん')).toBeInTheDocument();
  });

  it('著者名を表示する', () => {
    render(<BookList books={sampleBooks} onSelect={vi.fn()} />);
    expect(screen.getAllByText(/夏目漱石/)).toHaveLength(2);
  });

  it('貸出可能ステータスを表示する', () => {
    render(<BookList books={sampleBooks} onSelect={vi.fn()} />);
    expect(screen.getByText('貸出可')).toBeInTheDocument();
    expect(screen.getByText('貸出中')).toBeInTheDocument();
  });

  it('0件の場合は「該当する書籍が見つかりません」を表示する', () => {
    render(<BookList books={[]} onSelect={vi.fn()} />);
    expect(screen.getByText(/該当する書籍が見つかりません/)).toBeInTheDocument();
  });
});
