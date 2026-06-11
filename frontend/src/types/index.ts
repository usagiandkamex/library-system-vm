// 認証
export interface LoginRequest {
  username: string;
  password: string;
}

export interface LoginResponse {
  token: string;
  expiresAt: string; // ISO 8601
}

// 書籍検索
export interface LibrarySummary {
  libraryId: number;
  libraryName: string;
  isAvailable: boolean;
}

export interface BookSummary {
  bookId: number;
  title: string;
  author: string;
  publisher: string;
  publishedYear: number;
  libraries: LibrarySummary[];
}

export interface BookSearchResponse {
  totalCount: number;
  books: BookSummary[];
}

// 書籍詳細
export interface CollectionInfo {
  libraryId: number;
  libraryName: string;
  libraryAddress: string;
  isAvailable: boolean;
}

export interface BookDetailResponse {
  bookId: number;
  isbn: string;
  title: string;
  author: string;
  publisher: string;
  publishedYear: number;
  collections: CollectionInfo[];
}

// エラーレスポンス
export interface ApiError {
  status: number;
  message: string;
  timestamp: string;
}
