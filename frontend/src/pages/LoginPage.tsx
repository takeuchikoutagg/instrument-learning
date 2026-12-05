import { useState, type FormEvent } from 'react'
import { Link } from 'react-router'
import { useDemoLogin, useLogin } from '../api/auth'
import { errorMessages } from '../api/client'
import { FormErrors } from '../components/FormErrors'

// ログイン画面（プロトタイプの renderLogin）
export function LoginPage() {
  const login = useLogin()
  const demo = useDemoLogin()
  const [errors, setErrors] = useState<string[]>([])

  const onSubmit = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault()
    const form = new FormData(e.currentTarget)
    const email = String(form.get('email') ?? '').trim()
    const password = String(form.get('password') ?? '')

    if (!email || !password) {
      setErrors(['メールアドレスとパスワードを入力してください'])
      return
    }
    setErrors([])
    // 成功するとログイン状態になり、ホームへ移動する（GuestOnly）
    login.mutate({ email, password }, { onError: (error) => setErrors(errorMessages(error)) })
  }

  return (
    <main className="page">
      <div className="mt-7 mb-5 text-center">
        <div className="inline-grid size-16 place-items-center rounded-[18px] bg-brand text-[30px] font-bold text-white">器</div>
        <h2 className="mt-2.5 mb-0.5 text-[22px] font-bold">instrument-learning</h2>
        <p className="m-0 text-sm text-muted">手術器具の名前を、写真で覚えよう</p>
      </div>

      <form className="card stack" onSubmit={onSubmit} noValidate>
        <label className="field">
          <span>メールアドレス</span>
          <input type="email" name="email" autoComplete="email" required />
        </label>
        <label className="field">
          <span>パスワード</span>
          <input type="password" name="password" autoComplete="current-password" required />
        </label>
        <FormErrors messages={errors} />
        <button className="btn" type="submit" disabled={login.isPending || demo.isPending}>
          ログイン
        </button>
      </form>

      <div className="my-[18px] flex items-center gap-2.5 text-xs text-muted before:h-px before:flex-1 before:bg-line after:h-px after:flex-1 after:bg-line">
        または
      </div>
      {/* 成功するとデモ用ユーザーでログイン状態になり、ホームへ移動する（GuestOnly） */}
      <button
        type="button"
        className="btn btn-secondary"
        disabled={demo.isPending || login.isPending}
        onClick={() => {
          setErrors([])
          demo.mutate(undefined, { onError: (error) => setErrors(errorMessages(error)) })
        }}
      >
        デモで試す
      </button>
      <p className="hint text-center">登録せずに、サンプルデータで操作を試せます</p>

      <p className="mt-6 text-center text-sm">
        はじめての方は <Link to="/signup">アカウント登録</Link>
      </p>
    </main>
  )
}
