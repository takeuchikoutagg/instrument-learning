import { useState, type FormEvent } from 'react'
import { useRegister } from '../api/auth'
import { errorMessages } from '../api/client'
import { FormErrors } from '../components/FormErrors'
import { Header } from '../components/Header'

const NICKNAME_MAX_LENGTH = 20

const LABELS = { nickname: 'ニックネーム', email: 'メールアドレス', password: 'パスワード' }

// アカウント登録画面（プロトタイプの renderSignup）
export function SignupPage() {
  const register = useRegister()
  const [errors, setErrors] = useState<string[]>([])

  const onSubmit = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault()
    const form = new FormData(e.currentTarget)
    const nickname = String(form.get('nickname') ?? '').trim()
    const email = String(form.get('email') ?? '').trim()
    const password = String(form.get('password') ?? '')

    const message = !nickname
      ? 'ニックネームを入力してください'
      : [...nickname].length > NICKNAME_MAX_LENGTH
        ? `ニックネームは${NICKNAME_MAX_LENGTH}文字以内で入力してください`
        : !email || !password
          ? 'メールアドレスとパスワードを入力してください'
          : ''
    if (message) {
      setErrors([message])
      return
    }
    setErrors([])
    // 成功するとログイン状態になり、ホームへ移動する（GuestOnly）
    register.mutate({ nickname, email, password }, { onError: (error) => setErrors(errorMessages(error, LABELS)) })
  }

  return (
    <>
      <Header title="アカウント登録" back="/login" />
      <main className="page">
        <form className="card stack" onSubmit={onSubmit} noValidate>
          <label className="field">
            <span>ニックネーム（必須）</span>
            <input type="text" name="nickname" maxLength={NICKNAME_MAX_LENGTH} required />
            <div className="hint">1〜20文字。あとから変更できます</div>
          </label>
          <label className="field">
            <span>メールアドレス</span>
            <input type="email" name="email" autoComplete="email" required />
          </label>
          <label className="field">
            <span>パスワード</span>
            <input type="password" name="password" autoComplete="new-password" required />
          </label>
          <FormErrors messages={errors} />
          <button className="btn" type="submit" disabled={register.isPending}>
            登録してはじめる
          </button>
        </form>
      </main>
    </>
  )
}
