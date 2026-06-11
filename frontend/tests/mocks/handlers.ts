import { http, HttpResponse } from 'msw';
import type { BookSearchResponse, BookDetailResponse } from '../../src/types';

const searchResults: BookSearchResponse = {
  totalCount: 2,
  books: [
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
  ],
};

const bookDetail: BookDetailResponse = {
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
};

export const handlers = [
  http.get('/api/books/search', ({ request }) => {
    const url = new URL(request.url);
    const q = url.searchParams.get('q');
    if (!q) return HttpResponse.json({ status: 400, message: 'キーワードは必須です' }, { status: 400 });
    if (q === 'empty') return HttpResponse.json({ totalCount: 0, books: [] });
    return HttpResponse.json(searchResults);
  }),

  http.get('/api/books/:bookId', ({ params }) => {
    if (params.bookId === '1') return HttpResponse.json(bookDetail);
    return HttpResponse.json({ status: 404, message: '書籍が見つかりません' }, { status: 404 });
  }),

  http.post('/api/auth/login', async ({ request }) => {
    const body = (await request.json()) as { username: string; password: string };
    if (body.username === 'user01' && body.password === 'Password@123') {
      return HttpResponse.json({ token: 'mock-jwt-token', expiresAt: '2099-12-31T00:00:00Z' });
    }
    return HttpResponse.json(
      { status: 401, message: 'ユーザー名またはパスワードが正しくありません' },
      { status: 401 }
    );
  }),
];
