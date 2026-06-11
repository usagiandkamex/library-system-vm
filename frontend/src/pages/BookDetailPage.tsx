import { useEffect, useState } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import { BookDetail } from '../components/BookDetail';
import { getBookDetail } from '../services/bookService';
import type { BookDetailResponse } from '../types';

export function BookDetailPage() {
  const { bookId } = useParams<{ bookId: string }>();
  const navigate = useNavigate();
  const [book, setBook] = useState<BookDetailResponse | null>(null);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!bookId) return;
    getBookDetail(Number(bookId))
      .then(setBook)
      .catch(() => setError('書籍情報の取得に失敗しました。'))
      .finally(() => setIsLoading(false));
  }, [bookId]);

  if (isLoading) return <p>読み込み中...</p>;
  if (error) return <p style={{ color: '#721c24' }}>{error}</p>;
  if (!book) return <p>書籍が見つかりません。</p>;

  return (
    <div style={{ maxWidth: 900, margin: '32px auto', padding: '0 16px' }}>
      <BookDetail book={book} onBack={() => navigate(-1)} />
    </div>
  );
}
