import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import Box from '@mui/material/Box';
import Paper from '@mui/material/Paper';
import Typography from '@mui/material/Typography';
import { LoginForm } from '../components/LoginForm';
import { login } from '../services/authService';

export function LoginPage() {
  const navigate = useNavigate();
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleLogin = async (username: string, password: string) => {
    setIsLoading(true);
    setError(null);
    try {
      await login(username, password);
      navigate('/home');
    } catch {
      setError('ユーザー名またはパスワードが正しくありません');
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <Box sx={{ maxWidth: 420, mx: 'auto', mt: 10, px: 2 }}>
      <Typography variant="h4" component="h1" align="center" gutterBottom>
        サンプル市図書館
      </Typography>
      <Typography variant="subtitle1" align="center" color="text.secondary" sx={{ mb: 3 }}>
        蔵書検索システム
      </Typography>
      <Paper elevation={3} sx={{ p: 4 }}>
        <LoginForm onLogin={handleLogin} isLoading={isLoading} error={error} />
      </Paper>
    </Box>
  );
}
