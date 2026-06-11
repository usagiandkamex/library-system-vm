import type { BookDetailResponse } from '../types';

interface Props {
  book: BookDetailResponse;
  onBack: () => void;
}

export function BookDetail({ book, onBack }: Props) {
  return (
    <div>
      <button onClick={onBack} style={{ marginBottom: '16px' }}>← 戻る</button>

      <h2>{book.title}</h2>
      <table style={{ borderCollapse: 'collapse', marginBottom: '24px' }}>
        <tbody>
          <tr><th style={thStyle}>著者</th><td>{book.author}</td></tr>
          <tr><th style={thStyle}>出版社</th><td>{book.publisher}</td></tr>
          <tr><th style={thStyle}>出版年</th><td>{book.publishedYear}年</td></tr>
          <tr><th style={thStyle}>ISBN</th><td>{book.isbn}</td></tr>
        </tbody>
      </table>

      <h3>所蔵館一覧</h3>
      {book.collections.length === 0 ? (
        <p>この書籍を所蔵している図書館はありません。</p>
      ) : (
        <table style={{ borderCollapse: 'collapse', width: '100%' }}>
          <thead>
            <tr>
              <th style={thStyle}>図書館名</th>
              <th style={thStyle}>住所</th>
              <th style={thStyle}>貸出状況</th>
            </tr>
          </thead>
          <tbody>
            {book.collections.map((col) => (
              <tr key={col.libraryId}>
                <td style={tdStyle}>{col.libraryName}</td>
                <td style={tdStyle}>{col.libraryAddress}</td>
                <td style={tdStyle}>
                  <span
                    style={{
                      padding: '2px 8px',
                      borderRadius: 12,
                      backgroundColor: col.isAvailable ? '#d4edda' : '#f8d7da',
                      color: col.isAvailable ? '#155724' : '#721c24',
                    }}
                  >
                    {col.isAvailable ? '貸出可' : '貸出中'}
                  </span>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </div>
  );
}

const thStyle: React.CSSProperties = {
  textAlign: 'left',
  padding: '6px 12px',
  backgroundColor: '#f5f5f5',
  border: '1px solid #ddd',
};

const tdStyle: React.CSSProperties = {
  padding: '6px 12px',
  border: '1px solid #ddd',
};
