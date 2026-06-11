import type { BookSummary } from '../types';

interface Props {
  books: BookSummary[];
  onSelect: (bookId: number) => void;
}

export function BookList({ books, onSelect }: Props) {
  if (books.length === 0) {
    return <p>該当する書籍が見つかりません。別のキーワードでお試しください。</p>;
  }

  return (
    <ul style={{ listStyle: 'none', padding: 0 }}>
      {books.map((book) => {
        const anyAvailable = book.libraries.some((l) => l.isAvailable);
        return (
          <li
            key={book.bookId}
            onClick={() => onSelect(book.bookId)}
            style={{ border: '1px solid #ccc', borderRadius: 4, padding: '12px', marginBottom: '8px', cursor: 'pointer' }}
          >
            <strong>{book.title}</strong>
            <span style={{ marginLeft: 8, color: '#555' }}>{book.author}</span>
            <span style={{ marginLeft: 8, color: '#777', fontSize: '0.9em' }}>{book.publisher} ({book.publishedYear})</span>
            <span
              style={{
                marginLeft: 12,
                padding: '2px 8px',
                borderRadius: 12,
                fontSize: '0.85em',
                backgroundColor: anyAvailable ? '#d4edda' : '#f8d7da',
                color: anyAvailable ? '#155724' : '#721c24',
              }}
            >
              {anyAvailable ? '貸出可' : '貸出中'}
            </span>
          </li>
        );
      })}
    </ul>
  );
}
