import { useEffect, useState } from 'react';
import Typography from '@mui/material/Typography';
import Box from '@mui/material/Box';
import Alert from '@mui/material/Alert';
import CircularProgress from '@mui/material/CircularProgress';
import Table from '@mui/material/Table';
import TableBody from '@mui/material/TableBody';
import TableCell from '@mui/material/TableCell';
import TableContainer from '@mui/material/TableContainer';
import TableHead from '@mui/material/TableHead';
import TableRow from '@mui/material/TableRow';
import Paper from '@mui/material/Paper';
import Chip from '@mui/material/Chip';
import Button from '@mui/material/Button';
import { getMyReservations, cancelReservation } from '../services/reservationService';
import { RESERVATION_STATUS } from '../lib/reservationStatus';
import type { ReservationItem } from '../types';

export function MyReservationsPage() {
  const [reservations, setReservations] = useState<ReservationItem[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const load = () => {
    getMyReservations()
      .then((res) => setReservations(res.reservations))
      .catch(() => setError('予約の取得に失敗しました。'))
      .finally(() => setIsLoading(false));
  };

  useEffect(load, []);

  const handleCancel = async (reservationId: number) => {
    try {
      await cancelReservation(reservationId);
      setReservations((prev) =>
        prev.map((r) => (r.reservationId === reservationId ? { ...r, status: 'CANCELLED' } : r))
      );
    } catch {
      setError('予約のキャンセルに失敗しました。');
    }
  };

  return (
    <Box>
      <Typography variant="h4" component="h1" gutterBottom>
        自分の予約
      </Typography>
      {isLoading && <CircularProgress sx={{ mt: 2 }} />}
      {error && <Alert severity="error" sx={{ mt: 2 }}>{error}</Alert>}
      {!isLoading && !error && reservations.length === 0 && (
        <Typography color="text.secondary" sx={{ mt: 2 }}>
          予約がありません。
        </Typography>
      )}
      {!isLoading && !error && reservations.length > 0 && (
        <TableContainer component={Paper} sx={{ mt: 2 }}>
          <Table aria-label="予約一覧">
            <TableHead>
              <TableRow>
                <TableCell>書籍タイトル</TableCell>
                <TableCell>図書館</TableCell>
                <TableCell>予約日</TableCell>
                <TableCell>状態</TableCell>
                <TableCell>操作</TableCell>
              </TableRow>
            </TableHead>
            <TableBody>
              {reservations.map((r) => {
                const status = RESERVATION_STATUS[r.status];
                const cancellable = r.status === 'PENDING' || r.status === 'READY';
                return (
                  <TableRow key={r.reservationId}>
                    <TableCell>{r.title}</TableCell>
                    <TableCell>{r.libraryName}</TableCell>
                    <TableCell>{r.reservedAt}</TableCell>
                    <TableCell>
                      <Chip label={status.label} color={status.color} size="small" />
                    </TableCell>
                    <TableCell>
                      <Button
                        variant="outlined"
                        color="error"
                        size="small"
                        disabled={!cancellable}
                        onClick={() => handleCancel(r.reservationId)}
                      >
                        キャンセル
                      </Button>
                    </TableCell>
                  </TableRow>
                );
              })}
            </TableBody>
          </Table>
        </TableContainer>
      )}
    </Box>
  );
}
