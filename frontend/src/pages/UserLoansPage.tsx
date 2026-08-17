import { useEffect, useState } from 'react';
import Typography from '@mui/material/Typography';
import Box from '@mui/material/Box';
import Alert from '@mui/material/Alert';
import CircularProgress from '@mui/material/CircularProgress';
import FormControl from '@mui/material/FormControl';
import InputLabel from '@mui/material/InputLabel';
import Select from '@mui/material/Select';
import MenuItem from '@mui/material/MenuItem';
import type { SelectChangeEvent } from '@mui/material/Select';
import { LoanTable } from '../components/LoanTable';
import { getUsers, getUserLoans } from '../services/loanService';
import type { LoanItem, UserSummary } from '../types';

export function UserLoansPage() {
  const [users, setUsers] = useState<UserSummary[]>([]);
  const [selectedUserId, setSelectedUserId] = useState<number | ''>('');
  const [loans, setLoans] = useState<LoanItem[]>([]);
  const [loansLoaded, setLoansLoaded] = useState(false);
  const [isLoadingUsers, setIsLoadingUsers] = useState(true);
  const [isLoadingLoans, setIsLoadingLoans] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    getUsers()
      .then((res) => setUsers(res.users))
      .catch(() => setError('利用者一覧の取得に失敗しました。'))
      .finally(() => setIsLoadingUsers(false));
  }, []);

  const handleSelect = (event: SelectChangeEvent<number>) => {
    const userId = Number(event.target.value);
    setSelectedUserId(userId);
    setIsLoadingLoans(true);
    setError(null);
    setLoansLoaded(false);
    getUserLoans(userId)
      .then((res) => {
        setLoans(res.loans);
        setLoansLoaded(true);
      })
      .catch(() => setError('貸出履歴の取得に失敗しました。'))
      .finally(() => setIsLoadingLoans(false));
  };

  return (
    <Box>
      <Typography variant="h4" component="h1" gutterBottom>
        他ユーザーの貸出履歴
      </Typography>
      {isLoadingUsers && <CircularProgress sx={{ mt: 2 }} />}
      {error && <Alert severity="error" sx={{ mt: 2 }}>{error}</Alert>}
      {!isLoadingUsers && (
        <FormControl sx={{ mt: 2, minWidth: 240 }}>
          <InputLabel id="user-select-label">利用者を選択</InputLabel>
          <Select
            labelId="user-select-label"
            label="利用者を選択"
            value={selectedUserId}
            onChange={handleSelect}
          >
            {users.map((u) => (
              <MenuItem key={u.userId} value={u.userId}>
                {u.username}
                {u.role === 'ADMIN' ? '（管理者）' : ''}
              </MenuItem>
            ))}
          </Select>
        </FormControl>
      )}
      {isLoadingLoans && <CircularProgress sx={{ mt: 2, display: 'block' }} />}
      {!isLoadingLoans && loansLoaded && <LoanTable loans={loans} />}
    </Box>
  );
}
