import { describe, it, expect, vi } from 'vitest';
import { render, screen } from '@testing-library/react';
import { BookDetail } from '../../src/components/BookDetail';
import type { BookDetailResponse } from '../../src/types';

const sampleDetail: BookDetailResponse = {
  bookId: 1,
  isbn: '978-4-00-000001-0',
  title: '吾輩は猫である',
  author: '夏目漱石',
  publisher: '岩波書店',
  publishedYear: 1905,
  collections: [
    {
      collectionId: 10,
      libraryId: 1,
      libraryName: '中央図書館',
      libraryAddress: '東京都千代田区1-1',
      isAvailable: true,
    },
    {
      collectionId: 11,
      libraryId: 2,
      libraryName: '北図書館',
      libraryAddress: '東京都北区1-1',
      isAvailable: false,
    },
  ],
};

describe('BookDetail', () => {
  it('書籍タイトルを表示する', () => {
    render(<BookDetail book={sampleDetail} onBack={vi.fn()} />);
    expect(screen.getByText('吾輩は猫である')).toBeInTheDocument();
  });

  it('ISBN を表示する', () => {
    render(<BookDetail book={sampleDetail} onBack={vi.fn()} />);
    expect(screen.getByText('978-4-00-000001-0')).toBeInTheDocument();
  });

  it('全所蔵館を表示する', () => {
    render(<BookDetail book={sampleDetail} onBack={vi.fn()} />);
    expect(screen.getByText('中央図書館')).toBeInTheDocument();
    expect(screen.getByText('北図書館')).toBeInTheDocument();
  });

  it('各館の住所を表示する', () => {
    render(<BookDetail book={sampleDetail} onBack={vi.fn()} />);
    expect(screen.getByText('東京都千代田区1-1')).toBeInTheDocument();
    expect(screen.getByText('東京都北区1-1')).toBeInTheDocument();
  });

  it('貸出状況を表示する（貸出可・貸出中）', () => {
    render(<BookDetail book={sampleDetail} onBack={vi.fn()} />);
    expect(screen.getByText('貸出可')).toBeInTheDocument();
    expect(screen.getByText('貸出中')).toBeInTheDocument();
  });

  it('戻るボタンをクリックすると onBack が呼ばれる', () => {
    const onBack = vi.fn();
    render(<BookDetail book={sampleDetail} onBack={onBack} />);
    screen.getByRole('button', { name: /戻る/ }).click();
    expect(onBack).toHaveBeenCalled();
  });

  it('onReserve が渡されると予約ボタンを表示し、collectionId で呼び出す', () => {
    const onReserve = vi.fn();
    render(<BookDetail book={sampleDetail} onBack={vi.fn()} onReserve={onReserve} />);
    const buttons = screen.getAllByRole('button', { name: /予約する/ });
    expect(buttons).toHaveLength(2);
    buttons[0].click();
    expect(onReserve).toHaveBeenCalledWith(10);
  });

  it('onReserve がない場合は予約ボタンを表示しない', () => {
    render(<BookDetail book={sampleDetail} onBack={vi.fn()} />);
    expect(screen.queryByRole('button', { name: /予約する/ })).not.toBeInTheDocument();
  });
});
