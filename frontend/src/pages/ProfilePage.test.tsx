import { screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { describe, expect, it } from 'vitest'
import { me, mockFetch, renderApp } from '../test/helpers'

describe('プロフィール編集画面のログアウト', () => {
  it('確認で「キャンセル」を押すと何もしない', async () => {
    const fetch = mockFetch(() => ({ status: 200, body: me }))
    renderApp('/profile')

    await userEvent.click(await screen.findByRole('button', { name: 'ログアウト' }))
    expect(screen.getByRole('dialog', { name: 'ログアウトしますか？' })).toBeInTheDocument()
    await userEvent.click(screen.getByRole('button', { name: 'キャンセル' }))

    expect(screen.queryByRole('dialog')).not.toBeInTheDocument()
    expect(fetch.mock.calls.some(([, init]) => init?.method === 'DELETE')).toBe(false)
  })

  it('確認で「ログアウト」を押すとログアウトしてログイン画面へ', async () => {
    const fetch = mockFetch((_url, init) => (init.method === 'DELETE' ? { status: 204 } : { status: 200, body: me }))
    renderApp('/profile')

    await userEvent.click(await screen.findByRole('button', { name: 'ログアウト' }))
    const dialog = screen.getByRole('dialog')
    await userEvent.click(dialog.querySelector('button:last-child')!)

    await waitFor(() => expect(screen.getByTestId('path')).toHaveTextContent('/login'))
    expect(fetch.mock.calls.some(([url, init]) => url === '/api/session' && init?.method === 'DELETE')).toBe(true)
  })
})
