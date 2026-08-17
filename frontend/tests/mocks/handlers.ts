import { http, HttpResponse } from 'msw';
import type {
  BookSearchResponse,
  BookDetailResponse,
  LoanListResponse,
  UserListResponse,
  ReservationListResponse,
} from '../../src/types';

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
      collectionId: 1,
      libraryId: 1,
      libraryName: '中央図書館',
      libraryAddress: '東京都千代田区1-1',
      isAvailable: true,
    },
  ],
};

const myLoans: LoanListResponse = {
  totalCount: 2,
  loans: [
    {
      loanId: 10,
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
      loanId: 4,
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

const userList: UserListResponse = {
  users: [
    { userId: 2, username: 'user01', role: 'USER' },
    { userId: 3, username: 'user02', role: 'USER' },
  ],
};

const myReservations: ReservationListResponse = {
  totalCount: 1,
  reservations: [
    {
      reservationId: 1,
      userId: 2,
      username: 'user01',
      collectionId: 1,
      bookId: 1,
      title: '吾輩は猫である',
      libraryId: 1,
      libraryName: '中央図書館',
      reservedAt: '2026-08-10',
      status: 'PENDING',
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
    if (body.username === 'admin' && body.password === 'Password@123') {
      return HttpResponse.json({ token: 'mock-jwt-token', expiresAt: '2099-12-31T00:00:00Z', role: 'ADMIN' });
    }
    if (body.username === 'user01' && body.password === 'Password@123') {
      return HttpResponse.json({ token: 'mock-jwt-token', expiresAt: '2099-12-31T00:00:00Z', role: 'USER' });
    }
    return HttpResponse.json(
      { status: 401, message: 'ユーザー名またはパスワードが正しくありません' },
      { status: 401 }
    );
  }),

  http.get('/api/loans/me', () => HttpResponse.json(myLoans)),

  http.get('/api/loans/users', () => HttpResponse.json(userList)),

  http.get('/api/loans/users/:userId', () => HttpResponse.json(myLoans)),

  http.post('/api/books', async ({ request }) => {
    const body = (await request.json()) as { isbn: string; title: string };
    if (body.isbn === '9784000000001') {
      return HttpResponse.json(
        { error: 'DUPLICATE_ISBN', message: '指定された ISBN の書籍は既に登録されています。' },
        { status: 409 }
      );
    }
    return HttpResponse.json({ bookId: 101, ...body }, { status: 201 });
  }),

  http.post('/api/reservations', async ({ request }) => {
    const body = (await request.json()) as { collectionId: number };
    return HttpResponse.json(
      {
        reservationId: 99,
        userId: 2,
        username: 'user01',
        collectionId: body.collectionId,
        bookId: 1,
        title: '吾輩は猫である',
        libraryId: 1,
        libraryName: '中央図書館',
        reservedAt: '2026-08-17',
        status: 'PENDING',
      },
      { status: 201 }
    );
  }),

  http.get('/api/reservations/me', () => HttpResponse.json(myReservations)),

  http.delete('/api/reservations/:id', () => new HttpResponse(null, { status: 204 })),

  http.get('/api/reservations', () => HttpResponse.json(myReservations)),

  http.patch('/api/reservations/:id/status', async ({ request, params }) => {
    const body = (await request.json()) as { status: string };
    const base = myReservations.reservations[0];
    return HttpResponse.json({ ...base, reservationId: Number(params.id), status: body.status });
  }),
];
