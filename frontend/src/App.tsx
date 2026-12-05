import { Navigate, type RouteObject } from 'react-router'
import { AppLayout } from './components/AppLayout'
import { GuestOnly, RequireAuth } from './components/RouteGuards'
import { HomePage } from './pages/HomePage'
import { InstrumentDetailPage } from './pages/InstrumentDetailPage'
import { InstrumentListPage } from './pages/InstrumentListPage'
import { LoginPage } from './pages/LoginPage'
import { ProfilePage } from './pages/ProfilePage'
import { SignupPage } from './pages/SignupPage'
import { UserHomePage } from './pages/UserHomePage'

// 画面の一覧は設計7-1。
// 編集モードで「保存せずに画面を離れる」ときの確認（useBlocker）を使うため、
// ルートはオブジェクトで定義し、createBrowserRouter で使う（main.tsx）
export const routes: RouteObject[] = [
  {
    element: <AppLayout />,
    children: [
      {
        element: <GuestOnly />,
        children: [
          { path: '/login', element: <LoginPage /> },
          { path: '/signup', element: <SignupPage /> },
        ],
      },
      {
        element: <RequireAuth />,
        children: [
          { path: '/', element: <HomePage /> },
          { path: '/profile', element: <ProfilePage /> },
          { path: '/instruments', element: <InstrumentListPage /> },
          { path: '/instruments/:id', element: <InstrumentDetailPage /> },
          { path: '/users/:id', element: <UserHomePage /> },
        ],
      },
      { path: '*', element: <Navigate to="/" replace /> },
    ],
  },
]
