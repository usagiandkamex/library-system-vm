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
import Select from '@mui/material/Select';
import MenuItem from '@mui/material/MenuItem';
import type { SelectChangeEvent } from '@mui/material/Select';
import { getAllReservations, updateReservationStatus } from '../services/reservationService';
import { RESERVATION_STATUS, RESERVATION_STATUS_ORDER } from '../lib/reservationStatus';
import type { ReservationItem, ReservationStatus } from '../types';

export function ReservationManagementPage() {
  const [reservations, setReservations] = useState<ReservationItem[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    getAllReservations()
      .then((res) => setReservations(res.reservations))
      .catch(() => setError('予約の取得に失敗しました。'))
      .finally(() => setIsLoading(false));
  }, []);

  const handleStatusChange = async (
    reservationId: number,
    event: SelectChangeEvent<ReservationStatus>
  ) => {
    const status = event.target.value as ReservationStatus;
    try {
      await updateReservationStatus(reservationId, status);
      setReservations((prev) =>
        prev.map((r) => (r.reservationId === reservationId ? { ...r, status } : r))
      );
    } catch {
      setError('状態の変更に失敗しました。');
    }
  };

  return (
    <Box>
      <Typography variant="h4" component="h1" gutterBottom>
        予約管理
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
          <Table aria-label="全予約一覧">
            <TableHead>
              <TableRow>
                <TableCell>利用者</TableCell>
                <TableCell>書籍タイトル</TableCell>
                <TableCell>図書館</TableCell>
                <TableCell>予約日</TableCell>
                <TableCell>状態</TableCell>
              </TableRow>
            </TableHead>
            <TableBody>
              {reservations.map((r) => (
                <TableRow key={r.reservationId}>
                  <TableCell>{r.username}</TableCell>
                  <TableCell>{r.title}</TableCell>
                  <TableCell>{r.libraryName}</TableCell>
                  <TableCell>{r.reservedAt}</TableCell>
                  <TableCell>
                    <Select
                      size="small"
                      value={r.status}
                      onChange={(e) => handleStatusChange(r.reservationId, e)}
                      inputProps={{ 'aria-label': `状態 ${r.username}` }}
                    >
                      {RESERVATION_STATUS_ORDER.map((s) => (
                        <MenuItem key={s} value={s}>
                          {RESERVATION_STATUS[s].label}
                        </MenuItem>
                      ))}
                    </Select>
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </TableContainer>
      )}
    </Box>
  );
}
