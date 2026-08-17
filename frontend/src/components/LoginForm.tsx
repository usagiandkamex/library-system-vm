import { useState } from 'react';
import Box from '@mui/material/Box';
import TextField from '@mui/material/TextField';
import Button from '@mui/material/Button';
import Alert from '@mui/material/Alert';
import Stack from '@mui/material/Stack';

interface Props {
  onLogin: (username: string, password: string) => void;
  isLoading: boolean;
  error: string | null;
}

export function LoginForm({ onLogin, isLoading, error }: Props) {
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (username && password) {
      onLogin(username, password);
    }
  };

  return (
    <Box component="form" onSubmit={handleSubmit}>
      <Stack spacing={2}>
        <TextField
          id="username"
          label="ユーザー名"
          value={username}
          onChange={(e) => setUsername(e.target.value)}
          autoComplete="username"
          fullWidth
        />
        <TextField
          id="password"
          label="パスワード"
          type="password"
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          autoComplete="current-password"
          fullWidth
        />
        {error && <Alert severity="error" role="alert">{error}</Alert>}
        <Button
          type="submit"
          variant="contained"
          size="large"
          disabled={isLoading || !username || !password}
          fullWidth
        >
          {isLoading ? 'ログイン中...' : 'ログイン'}
        </Button>
      </Stack>
    </Box>
  );
}
