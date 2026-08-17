import { useEffect, useState } from 'react';
import Typography from '@mui/material/Typography';
import Box from '@mui/material/Box';
import Alert from '@mui/material/Alert';
import CircularProgress from '@mui/material/CircularProgress';
import { LoanTable } from '../components/LoanTable';
import { getMyLoans } from '../services/loanService';
import type { LoanItem } from '../types';

export function MyLoansPage() {
  const [loans, setLoans] = useState<LoanItem[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    getMyLoans()
      .then((res) => setLoans(res.loans))
      .catch(() => setError('貸出履歴の取得に失敗しました。'))
      .finally(() => setIsLoading(false));
  }, []);

  return (
    <Box>
      <Typography variant="h4" component="h1" gutterBottom>
        自分の貸出履歴
      </Typography>
      {isLoading && <CircularProgress sx={{ mt: 2 }} />}
      {error && <Alert severity="error" sx={{ mt: 2 }}>{error}</Alert>}
      {!isLoading && !error && <LoanTable loans={loans} />}
    </Box>
  );
}
