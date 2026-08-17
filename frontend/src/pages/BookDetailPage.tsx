import { useEffect, useState } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import Box from '@mui/material/Box';
import Alert from '@mui/material/Alert';
import Snackbar from '@mui/material/Snackbar';
import CircularProgress from '@mui/material/CircularProgress';
import axios from 'axios';
import { BookDetail } from '../components/BookDetail';
import { getBookDetail } from '../services/bookService';
import { createReservation } from '../services/reservationService';
import type { BookDetailResponse } from '../types';

export function BookDetailPage() {
  const { bookId } = useParams<{ bookId: string }>();
  const navigate = useNavigate();
  const [book, setBook] = useState<BookDetailResponse | null>(null);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [reservingId, setReservingId] = useState<number | null>(null);
  const [notice, setNotice] = useState<{ severity: 'success' | 'error'; text: string } | null>(null);

  useEffect(() => {
    if (!bookId) return;
    getBookDetail(Number(bookId))
      .then(setBook)
      .catch(() => setError('書籍情報の取得に失敗しました。'))
      .finally(() => setIsLoading(false));
  }, [bookId]);

  const handleReserve = async (collectionId: number) => {
    setReservingId(collectionId);
    try {
      await createReservation(collectionId);
      setNotice({ severity: 'success', text: '予約しました。' });
    } catch (err) {
      if (axios.isAxiosError(err) && err.response?.status === 409) {
        setNotice({ severity: 'error', text: 'この蔵書は既に予約済みです。' });
      } else {
        setNotice({ severity: 'error', text: '予約に失敗しました。' });
      }
    } finally {
      setReservingId(null);
    }
  };

  if (isLoading) return <CircularProgress />;
  if (error) return <Alert severity="error">{error}</Alert>;
  if (!book) return <Alert severity="warning">書籍が見つかりません。</Alert>;

  return (
    <Box>
      <BookDetail
        book={book}
        onBack={() => navigate(-1)}
        onReserve={handleReserve}
        reservingId={reservingId}
      />
      <Snackbar
        open={notice !== null}
        autoHideDuration={4000}
        onClose={() => setNotice(null)}
        anchorOrigin={{ vertical: 'bottom', horizontal: 'center' }}
      >
        {notice ? (
          <Alert severity={notice.severity} onClose={() => setNotice(null)}>
            {notice.text}
          </Alert>
        ) : undefined}
      </Snackbar>
    </Box>
  );
}
