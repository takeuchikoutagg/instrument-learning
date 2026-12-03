import { Navigate, Outlet } from 'react-router'
import { useMe } from '../api/auth'
import { NETWORK_ERROR_MESSAGE } from '../api/client'

function Loading({ failed }: { failed?: boolean }) {
  return (
    <div className="grid flex-1 place-items-center bg-white text-sm text-muted" role="status">
      {failed ? NETWORK_ERROR_MESSAGE : '読み込み中…'}
    </div>
  )
}

// ログインが必要な画面。ログインしていなければログイン画面へ
export function RequireAuth() {
  const { data: me, isPending, isError } = useMe()
  if (isPending) return <Loading />
  if (isError) return <Loading failed />
  if (!me) return <Navigate to="/login" replace />
  return <Outlet />
}

// ログイン・登録の画面。ログイン中ならホームへ
export function GuestOnly() {
  const { data: me, isPending, isError } = useMe()
  if (isPending) return <Loading />
  if (isError) return <Loading failed />
  if (me) return <Navigate to="/" replace />
  return <Outlet />
}
