import { useNavigate } from 'react-router-dom';
import Grid from '@mui/material/Grid';
import Card from '@mui/material/Card';
import CardActionArea from '@mui/material/CardActionArea';
import CardContent from '@mui/material/CardContent';
import Typography from '@mui/material/Typography';
import Box from '@mui/material/Box';
import SearchIcon from '@mui/icons-material/Search';
import HistoryIcon from '@mui/icons-material/History';
import AddCircleIcon from '@mui/icons-material/AddCircle';
import PeopleIcon from '@mui/icons-material/People';
import BookmarkIcon from '@mui/icons-material/Bookmark';
import EventNoteIcon from '@mui/icons-material/EventNote';
import { isAdmin } from '../services/authService';

interface FeatureCard {
  title: string;
  description: string;
  path: string;
  icon: React.ReactNode;
  adminOnly?: boolean;
}

const FEATURES: FeatureCard[] = [
  { title: '蔵書検索', description: 'タイトルや著者名で蔵書を検索します。', path: '/search', icon: <SearchIcon fontSize="large" color="primary" /> },
  { title: '自分の貸出履歴', description: 'これまでの自分の貸出履歴を確認します。', path: '/loans/me', icon: <HistoryIcon fontSize="large" color="primary" /> },
  { title: '自分の予約', description: '予約の確認とキャンセルを行います。', path: '/reservations/me', icon: <BookmarkIcon fontSize="large" color="primary" /> },
  { title: '蔵書追加', description: '新しい書籍を蔵書に追加します。', path: '/books/new', icon: <AddCircleIcon fontSize="large" color="primary" />, adminOnly: true },
  { title: '他ユーザーの貸出履歴', description: '利用者を選択して貸出履歴を確認します。', path: '/loans/users', icon: <PeopleIcon fontSize="large" color="primary" />, adminOnly: true },
  { title: '予約管理', description: '全ユーザーの予約を確認し状態を変更します。', path: '/reservations', icon: <EventNoteIcon fontSize="large" color="primary" />, adminOnly: true },
];

export function HomePage() {
  const navigate = useNavigate();
  const admin = isAdmin();
  const features = FEATURES.filter((f) => !f.adminOnly || admin);

  return (
    <Box>
      <Typography variant="h4" component="h1" gutterBottom>
        ホーム
      </Typography>
      <Typography variant="body1" color="text.secondary" sx={{ mb: 3 }}>
        利用する機能を選択してください。
      </Typography>
      <Grid container spacing={3}>
        {features.map((f) => (
          <Grid item xs={12} sm={6} key={f.path}>
            <Card>
              <CardActionArea onClick={() => navigate(f.path)}>
                <CardContent sx={{ display: 'flex', alignItems: 'center', gap: 2, minHeight: 120 }}>
                  {f.icon}
                  <Box>
                    <Typography variant="h6" component="h2">
                      {f.title}
                    </Typography>
                    <Typography variant="body2" color="text.secondary">
                      {f.description}
                    </Typography>
                  </Box>
                </CardContent>
              </CardActionArea>
            </Card>
          </Grid>
        ))}
      </Grid>
    </Box>
  );
}
