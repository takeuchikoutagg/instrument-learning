import { useCallback, useState } from 'react'
import { Link, useLocation, useNavigate } from 'react-router'
import { useMe } from '../api/auth'
import { useProgress } from '../api/progress'
import { Avatar } from '../components/Avatar'
import { Header } from '../components/Header'
import { ProgressCards } from '../components/ProgressCards'
import { Toast } from '../components/Toast'

// ホーム画面（プロトタイプの renderHome）
export function HomePage() {
  const { data: me } = useMe()
  const { data: progress, isError } = useProgress()
  const location = useLocation()
  const navigate = useNavigate()

  // ほかの画面から渡されたメッセージ（例：プロフィールを保存しました）を1回だけ出す
  const [toast, setToast] = useState<string | null>(() => (location.state as { toast?: string } | null)?.toast ?? null)
  const clearToast = useCallback(() => {
    setToast(null)
    // 再読み込みでもう一度出ないように、履歴からも消す
    navigate('.', { replace: true, state: null })
  }, [navigate])

  if (!me) return null

  return (
    <>
      <Header title="ホーム" />
      <main className="page">
        <Link to="/profile" className="card flex items-center gap-3 text-inherit no-underline" aria-label="プロフィールを編集">
          <Avatar nickname={me.nickname} avatarUrl={me.avatar_url} />
          <div>
            <div className="text-base font-bold">{me.nickname}</div>
            <div className="text-xs text-muted">プロフィールを編集</div>
          </div>
          <span className="ml-auto text-muted">›</span>
        </Link>

        <ProgressCards progress={progress} isError={isError} linkDepartments />

        <div className="mt-5">
          <Link to="/instruments" className="btn">
            すべての器具を見る
          </Link>
        </div>
      </main>
      <Toast message={toast} onDone={clearToast} />
    </>
  )
}
