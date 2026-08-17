import type { ReactNode } from 'react';
import { useNavigate, useLocation } from 'react-router-dom';
import AppBar from '@mui/material/AppBar';
import Toolbar from '@mui/material/Toolbar';
import Typography from '@mui/material/Typography';
import Button from '@mui/material/Button';
import Box from '@mui/material/Box';
import Container from '@mui/material/Container';
import { isAdmin } from '../services/authService';

interface NavItem {
  label: string;
  path: string;
  adminOnly?: boolean;
}

const NAV_ITEMS: NavItem[] = [
  { label: 'ホーム', path: '/home' },
  { label: '蔵書検索', path: '/search' },
  { label: '自分の貸出履歴', path: '/loans/me' },
  { label: '自分の予約', path: '/reservations/me' },
  { label: '蔵書追加', path: '/books/new', adminOnly: true },
  { label: '他ユーザーの貸出履歴', path: '/loans/users', adminOnly: true },
  { label: '予約管理', path: '/reservations', adminOnly: true },
];

export function Layout({ children }: { children: ReactNode }) {
  const navigate = useNavigate();
  const location = useLocation();
  const admin = isAdmin();

  const items = NAV_ITEMS.filter((item) => !item.adminOnly || admin);

  return (
    <Box sx={{ display: 'flex', flexDirection: 'column', minHeight: '100vh' }}>
      <AppBar position="static">
        <Toolbar>
          <Typography
            variant="h6"
            component="div"
            sx={{ cursor: 'pointer', mr: 4 }}
            onClick={() => navigate('/home')}
          >
            サンプル市図書館
          </Typography>
          <Box sx={{ flexGrow: 1, display: 'flex', gap: 1, flexWrap: 'wrap' }}>
            {items.map((item) => (
              <Button
                key={item.path}
                color="inherit"
                onClick={() => navigate(item.path)}
                sx={{
                  fontWeight: location.pathname === item.path ? 'bold' : 'normal',
                  textDecoration: location.pathname === item.path ? 'underline' : 'none',
                }}
              >
                {item.label}
              </Button>
            ))}
          </Box>
          <Button color="inherit" onClick={() => navigate('/logout')}>
            ログアウト
          </Button>
        </Toolbar>
      </AppBar>
      <Container component="main" maxWidth="md" sx={{ py: 4, flexGrow: 1 }}>
        {children}
      </Container>
    </Box>
  );
}
