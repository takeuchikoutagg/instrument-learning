import { act, screen, waitFor, within } from '@testing-library/react'
import { describe, expect, it } from 'vitest'
import { emptyProgress, me, mockFetch, renderApp } from '../test/helpers'
import { triggerIntersection } from '../test/intersectionObserver'

const sato = {
  id: 8, nickname: 'さとう', avatar_url: null, me: false,
  progress: {
    overall: { total: 26, learned: 13, rate: 50 },
    departments: [
      { id: 1, name: '整形外科', total: 12, learned: 6, rate: 50 },
      { id: 2, name: '消化器外科', total: 13, learned: 11, rate: 85 },
    ],
  },
}

const card = (id: number, name: string) => ({ id, name, image_url: null, departments: [{ id: 2, name: '消化器外科' }], learned: false })
type Page = { instruments: ReturnType<typeof card>[]; total: number; next_cursor: number | null }

function mockApi({ user = sato as object | null, pages = (() => ({ instruments: [card(1, 'ペアン鉗子'), card(2, 'コッヘル鉗子')], total: 2, next_cursor: null })) as (after: string | null) => Page } = {}) {
  mockFetch((url) => {
    if (url.startsWith('/api/users/8/learned_instruments')) {
      return { status: 200, body: pages(new URL(url, 'http://x').searchParams.get('after')) }
    }
    if (url === '/api/users/8') return user ? { status: 200, body: user } : { status: 404, body: { errors: { base: ['見つかりませんでした'] } } }
    if (url === '/api/progress') return { status: 200, body: emptyProgress }
    return { status: 200, body: me }
  })
}

describe('他のユーザーのホーム', () => {
  it('「◯◯さんのホーム」、閲覧のみの表示、進捗を表示し、診療科はリンクにしない', async () => {
    mockApi()
    renderApp('/users/8')

    expect(await screen.findByRole('heading', { name: 'さとうさんのホーム' })).toBeInTheDocument()
    expect(screen.getByText('閲覧のみ（変更はできません）')).toBeInTheDocument()
    expect(screen.getByText('50％')).toBeInTheDocument()
    expect(screen.getByText('消化器外科')).toBeInTheDocument()
    expect(screen.queryByRole('link', { name: /消化器外科/ })).not.toBeInTheDocument()
    expect(screen.queryByText('プロフィールを編集')).not.toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'ログアウト' })).not.toBeInTheDocument()
  })

  it('習得済みの器具を並べ、カードは器具詳細へのリンク（自分の習得状況のバッジは出さない）', async () => {
    mockApi()
    renderApp('/users/8')

    expect(await screen.findByRole('heading', { name: '習得済みの器具（2種類）' })).toBeInTheDocument()
    const pean = screen.getByRole('link', { name: 'ペアン鉗子' })
    expect(pean).toHaveAttribute('href', '/instruments/1')
    expect(within(pean).queryByText('未習得')).not.toBeInTheDocument()
  })

  it('習得済みの器具がなければ「まだ習得済みの器具はありません」', async () => {
    mockApi({ pages: () => ({ instruments: [], total: 0, next_cursor: null }) })
    renderApp('/users/8')

    expect(await screen.findByText('まだ習得済みの器具はありません')).toBeInTheDocument()
  })

  it('一番下が見えたら、続きの習得済みの器具を読み込む', async () => {
    const page1 = Array.from({ length: 30 }, (_, n) => card(n + 1, `器具${n + 1}`))
    const page2 = [card(31, '器具31'), card(32, '器具32')]
    mockApi({ pages: (after) => (after === '30' ? { instruments: page2, total: 32, next_cursor: null } : { instruments: page1, total: 32, next_cursor: 30 }) })
    renderApp('/users/8')

    expect(await screen.findAllByRole('link', { name: /^器具\d+$/ })).toHaveLength(30)
    act(() => triggerIntersection(screen.getByTestId('list-end')))
    await waitFor(() => expect(screen.getAllByRole('link', { name: /^器具\d+$/ })).toHaveLength(32))
  })

  it('自分の ID ならホームへ移動する', async () => {
    mockApi({ user: { ...sato, me: true } })
    renderApp('/users/8')

    await waitFor(() => expect(screen.getByTestId('path')).toHaveTextContent(/^\/$/))
  })

  it('見られない・存在しないユーザー（404）ならホームへ移動する', async () => {
    mockApi({ user: null })
    renderApp('/users/8')

    await waitFor(() => expect(screen.getByTestId('path')).toHaveTextContent(/^\/$/))
  })
})
