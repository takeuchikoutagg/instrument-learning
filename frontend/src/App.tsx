import { Navigate, Route, Routes } from 'react-router'
import { GuestOnly, RequireAuth } from './components/RouteGuards'
import { HomePage } from './pages/HomePage'
import { InstrumentDetailPage } from './pages/InstrumentDetailPage'
import { InstrumentListPage } from './pages/InstrumentListPage'
import { LoginPage } from './pages/LoginPage'
import { ProfilePage } from './pages/ProfilePage'
import { SignupPage } from './pages/SignupPage'

// 画面の一覧は設計7-1
export function AppRoutes() {
  return (
    <div className="app">
      <Routes>
        <Route element={<GuestOnly />}>
          <Route path="/login" element={<LoginPage />} />
          <Route path="/signup" element={<SignupPage />} />
        </Route>
        <Route element={<RequireAuth />}>
          <Route path="/" element={<HomePage />} />
          <Route path="/profile" element={<ProfilePage />} />
          <Route path="/instruments" element={<InstrumentListPage />} />
          <Route path="/instruments/:id" element={<InstrumentDetailPage />} />
        </Route>
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </div>
  )
}
