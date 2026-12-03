import { screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'
import { me, mockFetch, renderApp, unauthorized } from './test/helpers'

describe('画面の移動', () => {
  it('ログインしていないのにホームを開くとログイン画面へ', async () => {
    mockFetch(() => unauthorized)
    renderApp('/')

    expect(await screen.findByRole('button', { name: 'ログイン' })).toBeInTheDocument()
    expect(screen.getByTestId('path')).toHaveTextContent('/login')
  })

  it('ログイン中にログイン画面を開くとホームへ', async () => {
    mockFetch(() => ({ status: 200, body: me }))
    renderApp('/login')

    expect(await screen.findByText('たなか')).toBeInTheDocument()
    expect(screen.getByTestId('path')).toHaveTextContent(/^\/$/)
  })

  it('ログイン中は右上に自分のアイコン（頭文字）が表示され、ホームへのリンクになる', async () => {
    mockFetch(() => ({ status: 200, body: me }))
    renderApp('/profile')

    const link = await screen.findByRole('link', { name: 'ホームへ（たなか）' })
    expect(link).toHaveAttribute('href', '/')
    expect(link).toHaveTextContent('た')
  })

  it('確認している間は「読み込み中…」を表示する', () => {
    mockFetch(() => unauthorized)
    renderApp('/')

    expect(screen.getByRole('status')).toHaveTextContent('読み込み中…')
  })
})
