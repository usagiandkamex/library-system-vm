import List from '@mui/material/List';
import ListItem from '@mui/material/ListItem';
import ListItemButton from '@mui/material/ListItemButton';
import ListItemText from '@mui/material/ListItemText';
import Chip from '@mui/material/Chip';
import Typography from '@mui/material/Typography';
import Paper from '@mui/material/Paper';
import type { BookSummary } from '../types';

interface Props {
  books: BookSummary[];
  onSelect: (bookId: number) => void;
}

export function BookList({ books, onSelect }: Props) {
  if (books.length === 0) {
    return (
      <Typography color="text.secondary" sx={{ mt: 2 }}>
        該当する書籍が見つかりません。別のキーワードでお試しください。
      </Typography>
    );
  }

  return (
    <Paper variant="outlined" sx={{ mt: 2 }}>
      <List disablePadding>
        {books.map((book) => {
          const anyAvailable = book.libraries.some((l) => l.isAvailable);
          return (
            <ListItem key={book.bookId} disablePadding divider>
              <ListItemButton onClick={() => onSelect(book.bookId)}>
                <ListItemText
                  primary={book.title}
                  secondary={`${book.author} ／ ${book.publisher}（${book.publishedYear}）`}
                />
                <Chip
                  label={anyAvailable ? '貸出可' : '貸出中'}
                  color={anyAvailable ? 'success' : 'error'}
                  size="small"
                />
              </ListItemButton>
            </ListItem>
          );
        })}
      </List>
    </Paper>
  );
}
