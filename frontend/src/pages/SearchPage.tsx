import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import Box from '@mui/material/Box';
import Typography from '@mui/material/Typography';
import Alert from '@mui/material/Alert';
import { SearchForm } from '../components/SearchForm';
import { BookList } from '../components/BookList';
import { searchBooks } from '../services/bookService';
import type { BookSummary } from '../types';

export function SearchPage() {
  const navigate = useNavigate();
  const [books, setBooks] = useState<BookSummary[]>([]);
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [searched, setSearched] = useState(false);

  const handleSearch = async (keyword: string) => {
    setIsLoading(true);
    setError(null);
    try {
      const result = await searchBooks(keyword);
      setBooks(result.books);
      setSearched(true);
    } catch {
      setError('検索中にエラーが発生しました。再試行してください。');
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <Box>
      <Typography variant="h4" component="h1" gutterBottom>
        蔵書検索
      </Typography>
      <SearchForm onSearch={handleSearch} isLoading={isLoading} />
      {error && <Alert severity="error" sx={{ mt: 2 }}>{error}</Alert>}
      {searched && <BookList books={books} onSelect={(id) => navigate(`/books/${id}`)} />}
    </Box>
  );
}
