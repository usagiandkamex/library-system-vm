import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { searchBooks, getBookDetail } from '../../src/services/bookService';

// axios モック
vi.mock('../../src/lib/apiClient', () => ({
  default: {
    get: vi.fn(),
  },
}));

import apiClient from '../../src/lib/apiClient';

describe('bookService', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    localStorage.setItem('token', 'mock-token');
  });

  afterEach(() => {
    localStorage.clear();
  });

  it('searchBooks: キーワードで検索してレスポンスをマッピングする', async () => {
    const mockData = {
      data: {
        totalCount: 1,
        books: [
          {
            bookId: 1,
            title: '吾輩は猫である',
            author: '夏目漱石',
            publisher: '岩波書店',
            publishedYear: 1905,
            libraries: [{ libraryId: 1, libraryName: '中央図書館', isAvailable: true }],
          },
        ],
      },
    };
    (apiClient.get as ReturnType<typeof vi.fn>).mockResolvedValue(mockData);

    const result = await searchBooks('猫');

    expect(apiClient.get).toHaveBeenCalledWith('/books/search', { params: { q: '猫' } });
    expect(result.totalCount).toBe(1);
    expect(result.books[0].title).toBe('吾輩は猫である');
    expect(result.books[0].libraries[0].isAvailable).toBe(true);
  });

  it('getBookDetail: 書籍IDで詳細を取得する', async () => {
    const mockData = {
      data: {
        bookId: 1,
        isbn: '978-4-00-000001-0',
        title: '吾輩は猫である',
        author: '夏目漱石',
        publisher: '岩波書店',
        publishedYear: 1905,
        collections: [
          {
            libraryId: 1,
            libraryName: '中央図書館',
            libraryAddress: '東京都千代田区1-1',
            isAvailable: true,
          },
        ],
      },
    };
    (apiClient.get as ReturnType<typeof vi.fn>).mockResolvedValue(mockData);

    const result = await getBookDetail(1);

    expect(apiClient.get).toHaveBeenCalledWith('/books/1');
    expect(result.bookId).toBe(1);
    expect(result.collections[0].libraryName).toBe('中央図書館');
  });
});
