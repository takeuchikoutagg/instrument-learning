import { useState } from 'react'
import { useNavigate } from 'react-router'
import { useLogout } from '../api/auth'
import { ConfirmDialog } from '../components/ConfirmDialog'
import { Header } from '../components/Header'

// プロフィール編集画面（プロトタイプの renderProfile）。
// ニックネーム・画像の編集は段階8で追加する。ログアウトはこの画面の一番下だけに置く（要件12章）
export function ProfilePage() {
  const navigate = useNavigate()
  const logout = useLogout()
  const [confirming, setConfirming] = useState(false)

  const onLogout = () => {
    logout.mutate(undefined, {
      onSuccess: () => navigate('/login', { replace: true }),
      onSettled: () => setConfirming(false),
    })
  }

  return (
    <>
      <Header title="プロフィール編集" back="/" />
      <main className="page">
        <div className="mt-10">
          <button type="button" className="btn btn-ghost" onClick={() => setConfirming(true)}>
            ログアウト
          </button>
        </div>
      </main>
      {confirming && (
        <ConfirmDialog
          title="ログアウトしますか？"
          okLabel="ログアウト"
          cancelLabel="キャンセル"
          busy={logout.isPending}
          onOk={onLogout}
          onCancel={() => setConfirming(false)}
        />
      )}
    </>
  )
}
