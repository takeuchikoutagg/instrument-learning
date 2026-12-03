import { screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { describe, expect, it } from 'vitest'
import { me, mockFetch, renderApp, unauthorized } from '../test/helpers'

async function fill({ nickname = 'たなか', email = 'tanaka@example.com', password = 'password123' }) {
  if (nickname) await userEvent.type(await screen.findByLabelText(/^ニックネーム（必須）/), nickname)
  if (email) await userEvent.type(screen.getByLabelText('メールアドレス'), email)
  if (password) await userEvent.type(screen.getByLabelText('パスワード'), password)
  await userEvent.click(screen.getByRole('button', { name: '登録してはじめる' }))
}

describe('アカウント登録画面', () => {
  it('ニックネームが空ならエラー', async () => {
    mockFetch(() => unauthorized)
    renderApp('/signup')
    await screen.findByLabelText(/^ニックネーム（必須）/)

    await fill({ nickname: '' })
    expect(screen.getByRole('alert')).toHaveTextContent('ニックネームを入力してください')
  })

  it('ニックネームが21文字ならエラー', async () => {
    mockFetch(() => unauthorized)
    renderApp('/signup')
    const input = await screen.findByLabelText(/^ニックネーム（必須）/)
    input.removeAttribute('maxlength') // 貼り付けなどで入った場合を想定

    await fill({ nickname: 'あ'.repeat(21) })
    expect(screen.getByRole('alert')).toHaveTextContent('ニックネームは20文字以内で入力してください')
  })

  it('サーバーの入力エラー（422）を項目名つきで表示する', async () => {
    mockFetch((url) =>
      url === '/api/registration'
        ? { status: 422, body: { errors: { password: ['は8文字以上で入力してください'], email: ['はすでに存在します'] } } }
        : unauthorized,
    )
    renderApp('/signup')

    await fill({ password: 'short' })
    const alert = await screen.findByRole('alert')
    expect(alert).toHaveTextContent('パスワードは8文字以上で入力してください')
    expect(alert).toHaveTextContent('メールアドレスはすでに存在します')
  })

  it('登録に成功するとホームへ移動する', async () => {
    let registered = false
    const fetch = mockFetch((url) => {
      if (url === '/api/registration') {
        registered = true
        return { status: 201, body: me }
      }
      return registered ? { status: 200, body: me } : unauthorized
    })
    renderApp('/signup')

    await fill({})
    await waitFor(() => expect(screen.getByTestId('path')).toHaveTextContent(/^\/$/))
    const [, init] = fetch.mock.calls.find(([url]) => url === '/api/registration')!
    expect(JSON.parse(String(init?.body))).toEqual({ nickname: 'たなか', email: 'tanaka@example.com', password: 'password123' })
  })
})
