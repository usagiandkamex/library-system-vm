import { BrowserRouter, Routes, Route, Navigate } from 'react-router-dom';
import { LoginPage } from './pages/LoginPage';
import { HomePage } from './pages/HomePage';
import { SearchPage } from './pages/SearchPage';
import { BookDetailPage } from './pages/BookDetailPage';
import { MyLoansPage } from './pages/MyLoansPage';
import { UserLoansPage } from './pages/UserLoansPage';
import { AddBookPage } from './pages/AddBookPage';
import { MyReservationsPage } from './pages/MyReservationsPage';
import { ReservationManagementPage } from './pages/ReservationManagementPage';
import { LogoutPage } from './pages/LogoutPage';
import { Layout } from './components/Layout';
import { isAuthenticated, isAdmin } from './services/authService';

function RequireAuth({ children }: { children: React.ReactElement }) {
  if (!isAuthenticated()) {
    return <Navigate to="/login" replace />;
  }
  return children;
}

function RequireAdmin({ children }: { children: React.ReactElement }) {
  if (!isAuthenticated()) {
    return <Navigate to="/login" replace />;
  }
  if (!isAdmin()) {
    return <Navigate to="/home" replace />;
  }
  return children;
}

function protectedLayout(element: React.ReactElement) {
  return (
    <RequireAuth>
      <Layout>{element}</Layout>
    </RequireAuth>
  );
}

function adminLayout(element: React.ReactElement) {
  return (
    <RequireAdmin>
      <Layout>{element}</Layout>
    </RequireAdmin>
  );
}

function App() {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/login" element={<LoginPage />} />
        <Route path="/logout" element={<LogoutPage />} />
        <Route path="/home" element={protectedLayout(<HomePage />)} />
        <Route path="/search" element={protectedLayout(<SearchPage />)} />
        <Route path="/books/:bookId" element={protectedLayout(<BookDetailPage />)} />
        <Route path="/loans/me" element={protectedLayout(<MyLoansPage />)} />
        <Route path="/reservations/me" element={protectedLayout(<MyReservationsPage />)} />
        <Route path="/books/new" element={adminLayout(<AddBookPage />)} />
        <Route path="/loans/users" element={adminLayout(<UserLoansPage />)} />
        <Route path="/reservations" element={adminLayout(<ReservationManagementPage />)} />
        <Route path="/" element={<Navigate to="/home" replace />} />
        <Route path="*" element={<Navigate to="/home" replace />} />
      </Routes>
    </BrowserRouter>
  );
}

export default App;
