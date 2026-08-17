import Box from '@mui/material/Box';
import Button from '@mui/material/Button';
import Typography from '@mui/material/Typography';
import Table from '@mui/material/Table';
import TableBody from '@mui/material/TableBody';
import TableCell from '@mui/material/TableCell';
import TableContainer from '@mui/material/TableContainer';
import TableHead from '@mui/material/TableHead';
import TableRow from '@mui/material/TableRow';
import Paper from '@mui/material/Paper';
import Chip from '@mui/material/Chip';
import ArrowBackIcon from '@mui/icons-material/ArrowBack';
import type { BookDetailResponse } from '../types';

interface Props {
  book: BookDetailResponse;
  onBack: () => void;
  onReserve?: (collectionId: number) => void;
  reservingId?: number | null;
}

export function BookDetail({ book, onBack, onReserve, reservingId }: Props) {
  return (
    <Box>
      <Button startIcon={<ArrowBackIcon />} onClick={onBack} sx={{ mb: 2 }}>
        戻る
      </Button>

      <Typography variant="h4" component="h2" gutterBottom>
        {book.title}
      </Typography>

      <TableContainer component={Paper} variant="outlined" sx={{ mb: 3, maxWidth: 480 }}>
        <Table size="small">
          <TableBody>
            <TableRow>
              <TableCell component="th" sx={{ fontWeight: 'bold', width: 120 }}>著者</TableCell>
              <TableCell>{book.author}</TableCell>
            </TableRow>
            <TableRow>
              <TableCell component="th" sx={{ fontWeight: 'bold' }}>出版社</TableCell>
              <TableCell>{book.publisher}</TableCell>
            </TableRow>
            <TableRow>
              <TableCell component="th" sx={{ fontWeight: 'bold' }}>出版年</TableCell>
              <TableCell>{book.publishedYear}年</TableCell>
            </TableRow>
            <TableRow>
              <TableCell component="th" sx={{ fontWeight: 'bold' }}>ISBN</TableCell>
              <TableCell>{book.isbn}</TableCell>
            </TableRow>
          </TableBody>
        </Table>
      </TableContainer>

      <Typography variant="h6" component="h3" gutterBottom>
        所蔵館一覧
      </Typography>
      {book.collections.length === 0 ? (
        <Typography color="text.secondary">この書籍を所蔵している図書館はありません。</Typography>
      ) : (
        <TableContainer component={Paper} variant="outlined">
          <Table size="small">
            <TableHead>
              <TableRow>
                <TableCell>図書館名</TableCell>
                <TableCell>住所</TableCell>
                <TableCell>貸出状況</TableCell>
                {onReserve && <TableCell>予約</TableCell>}
              </TableRow>
            </TableHead>
            <TableBody>
              {book.collections.map((col) => (
                <TableRow key={col.libraryId}>
                  <TableCell>{col.libraryName}</TableCell>
                  <TableCell>{col.libraryAddress}</TableCell>
                  <TableCell>
                    <Chip
                      label={col.isAvailable ? '貸出可' : '貸出中'}
                      color={col.isAvailable ? 'success' : 'error'}
                      size="small"
                    />
                  </TableCell>
                  {onReserve && (
                    <TableCell>
                      <Button
                        variant="outlined"
                        size="small"
                        disabled={reservingId === col.collectionId}
                        onClick={() => onReserve(col.collectionId)}
                      >
                        {reservingId === col.collectionId ? '予約中...' : '予約する'}
                      </Button>
                    </TableCell>
                  )}
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </TableContainer>
      )}
    </Box>
  );
}
