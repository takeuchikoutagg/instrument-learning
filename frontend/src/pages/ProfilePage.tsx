import { useEffect, useMemo, useState, type ChangeEvent, type FormEvent } from 'react'
import { useNavigate } from 'react-router'
import { useLogout, useMe, useUpdateProfile } from '../api/auth'
import { errorMessages } from '../api/client'
import { Avatar } from '../components/Avatar'
import { ConfirmDialog } from '../components/ConfirmDialog'
import { FormErrors } from '../components/FormErrors'
import { Header } from '../components/Header'

const ACCEPTED_TYPES = ['image/jpeg', 'image/png', 'image/webp']
const MAX_BYTES = 5 * 1024 * 1024
const NICKNAME_MAX_LENGTH = 20
const LABELS = { nickname: 'ニックネーム', avatar: 'プロフィール画像' }

// プロフィール編集画面（要件3-3、プロトタイプの renderProfile）。
// ログアウトはこの画面の一番下だけに置く（要件12章）
export function ProfilePage() {
  const navigate = useNavigate()
  const { data: me } = useMe()
  const update = useUpdateProfile()
  const logout = useLogout()
  const [confirming, setConfirming] = useState(false)

  const [nickname, setNickname] = useState(me?.nickname ?? '')
  const [file, setFile] = useState<File | null>(null) // 新しく選んだ画像
  const [removed, setRemoved] = useState(false) // 今の画像を削除する
  const [avatarError, setAvatarError] = useState('')
  const [errors, setErrors] = useState<string[]>([])

  // 選んだ画像は、保存する前にその場でプレビューする（丸く切り抜いた形）
  const fileUrl = useMemo(() => (file ? URL.createObjectURL(file) : null), [file])
  useEffect(() => () => {
    if (fileUrl) URL.revokeObjectURL(fileUrl)
  }, [fileUrl])
  const previewUrl = fileUrl ?? (removed ? null : (me?.avatar_url ?? null))

  if (!me) return null

  const onFileChange = (e: ChangeEvent<HTMLInputElement>) => {
    const selected = e.target.files?.[0]
    e.target.value = '' // 同じファイルを選び直せるように
    setAvatarError('')
    if (!selected) return
    if (!ACCEPTED_TYPES.includes(selected.type)) return setAvatarError('JPEG／PNG／WebPの画像を選んでください')
    if (selected.size > MAX_BYTES) return setAvatarError('5MB以下の画像を選んでください')
    setFile(selected)
    setRemoved(false)
  }

  const onClear = () => {
    setFile(null)
    setRemoved(true)
    setAvatarError('')
  }

  const onSubmit = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault()
    const trimmed = nickname.trim()
    if (!trimmed || [...trimmed].length > NICKNAME_MAX_LENGTH) {
      setErrors(['ニックネームは1〜20文字で入力してください'])
      return
    }
    setErrors([])

    const form = new FormData()
    form.append('nickname', trimmed)
    if (file) form.append('avatar', file)
    else if (removed && me.avatar_url) form.append('remove_avatar', 'true')

    update.mutate(form, {
      // 保存したらホームへ。ホームで「プロフィールを保存しました」と出す（プロトタイプと同じ）
      onSuccess: () => navigate('/', { state: { toast: 'プロフィールを保存しました' } }),
      onError: (error) => setErrors(errorMessages(error, LABELS)),
    })
  }

  return (
    <>
      <Header title="プロフィール編集" back="/" />
      <main className="page">
        <form className="card stack" onSubmit={onSubmit} noValidate>
          <div className="text-center">
            <div data-testid="avatar-preview">
              <Avatar nickname={nickname.trim() || me.nickname} avatarUrl={previewUrl} size="lg" />
            </div>
            <div className="mt-2.5 flex justify-center gap-2">
              <label className="btn btn-sm btn-secondary" htmlFor="avatar-input">
                画像を選ぶ
              </label>
              <button type="button" className="btn btn-sm btn-ghost" onClick={onClear} disabled={!previewUrl}>
                画像を削除
              </button>
            </div>
            <input
              id="avatar-input"
              type="file"
              accept={ACCEPTED_TYPES.join(',')}
              className="sr-only"
              aria-label="プロフィール画像を選ぶ"
              onChange={onFileChange}
            />
            <div className="hint">JPEG／PNG／WebP、5MBまで。正方形に切り抜かれます</div>
            {avatarError && (
              <div className="error" role="alert">
                {avatarError}
              </div>
            )}
          </div>

          <label className="field">
            <span>ニックネーム</span>
            <input
              type="text"
              name="nickname"
              maxLength={NICKNAME_MAX_LENGTH}
              value={nickname}
              onChange={(e) => setNickname(e.target.value)}
              required
            />
            <div className="hint">1〜20文字</div>
          </label>
          <FormErrors messages={errors} />
          {/* プロトタイプの「あなたにだけ表示されます」は、全員に公開する今の仕様に合わせて直した（設計14章） */}
          <p className="hint">ニックネームとプロフィール画像は、ログインしている全ユーザーに表示されます。</p>
          <button className="btn" type="submit" disabled={update.isPending}>
            保存する
          </button>
        </form>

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
          onOk={() =>
            logout.mutate(undefined, {
              onSuccess: () => navigate('/login', { replace: true }),
              onSettled: () => setConfirming(false),
            })
          }
          onCancel={() => setConfirming(false)}
        />
      )}
    </>
  )
}
