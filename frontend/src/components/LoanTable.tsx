import Table from '@mui/material/Table';
import TableBody from '@mui/material/TableBody';
import TableCell from '@mui/material/TableCell';
import TableContainer from '@mui/material/TableContainer';
import TableHead from '@mui/material/TableHead';
import TableRow from '@mui/material/TableRow';
import Paper from '@mui/material/Paper';
import Chip from '@mui/material/Chip';
import Typography from '@mui/material/Typography';
import type { LoanItem, LoanStatus } from '../types';

const STATUS_LABEL: Record<LoanStatus, { label: string; color: 'success' | 'warning' | 'error' }> = {
  BORROWED: { label: '貸出中', color: 'warning' },
  RETURNED: { label: '返却済', color: 'success' },
  OVERDUE: { label: '延滞', color: 'error' },
};

export function LoanTable({ loans }: { loans: LoanItem[] }) {
  if (loans.length === 0) {
    return (
      <Typography color="text.secondary" sx={{ mt: 2 }}>
        貸出履歴がありません。
      </Typography>
    );
  }

  return (
    <TableContainer component={Paper} sx={{ mt: 2 }}>
      <Table aria-label="貸出履歴">
        <TableHead>
          <TableRow>
            <TableCell>書籍タイトル</TableCell>
            <TableCell>図書館</TableCell>
            <TableCell>貸出日</TableCell>
            <TableCell>返却期限</TableCell>
            <TableCell>返却日</TableCell>
            <TableCell>状態</TableCell>
          </TableRow>
        </TableHead>
        <TableBody>
          {loans.map((loan) => {
            const status = STATUS_LABEL[loan.status];
            return (
              <TableRow key={loan.loanId}>
                <TableCell>{loan.title}</TableCell>
                <TableCell>{loan.libraryName}</TableCell>
                <TableCell>{loan.borrowedAt}</TableCell>
                <TableCell>{loan.dueDate}</TableCell>
                <TableCell>{loan.returnedAt ?? '—'}</TableCell>
                <TableCell>
                  <Chip label={status.label} color={status.color} size="small" />
                </TableCell>
              </TableRow>
            );
          })}
        </TableBody>
      </Table>
    </TableContainer>
  );
}
