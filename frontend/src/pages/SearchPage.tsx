import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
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
    <div style={{ maxWidth: 900, margin: '32px auto', padding: '0 16px' }}>
      <h1>図書館蔵書検索</h1>
      <SearchForm onSearch={handleSearch} isLoading={isLoading} />
      {error && <p style={{ color: '#721c24' }}>{error}</p>}
      {searched && <BookList books={books} onSelect={(id) => navigate(`/books/${id}`)} />}
    </div>
  );
}
