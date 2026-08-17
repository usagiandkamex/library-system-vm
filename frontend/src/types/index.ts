// 認証
export type Role = 'USER' | 'ADMIN';

export interface LoginRequest {
  username: string;
  password: string;
}

export interface LoginResponse {
  token: string;
  expiresAt: string; // ISO 8601
  role: Role;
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
  collectionId: number;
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

// 貸出履歴
export type LoanStatus = 'BORROWED' | 'RETURNED' | 'OVERDUE';

export interface LoanItem {
  loanId: number;
  bookId: number;
  title: string;
  libraryId: number;
  libraryName: string;
  borrowedAt: string; // ISO date
  dueDate: string; // ISO date
  returnedAt: string | null; // ISO date or null
  status: LoanStatus;
}

export interface LoanListResponse {
  totalCount: number;
  loans: LoanItem[];
}

// 利用者一覧（管理者用）
export interface UserSummary {
  userId: number;
  username: string;
  role: Role;
}

export interface UserListResponse {
  users: UserSummary[];
}

// 蔵書追加（管理者用）
export interface CreateBookRequest {
  isbn: string;
  title: string;
  author: string;
  publisher: string;
  publishedYear: number;
}

export interface BookResponse {
  bookId: number;
  isbn: string;
  title: string;
  author: string;
  publisher: string;
  publishedYear: number;
}

// 予約
export type ReservationStatus = 'PENDING' | 'READY' | 'CANCELLED' | 'COMPLETED';

export interface ReservationItem {
  reservationId: number;
  userId: number;
  username: string;
  collectionId: number;
  bookId: number;
  title: string;
  libraryId: number;
  libraryName: string;
  reservedAt: string; // ISO date
  status: ReservationStatus;
}

export interface ReservationListResponse {
  totalCount: number;
  reservations: ReservationItem[];
}

export interface CreateReservationRequest {
  collectionId: number;
}
