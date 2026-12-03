import { screen, within } from '@testing-library/react'
import { describe, expect, it } from 'vitest'
import { NETWORK_ERROR_MESSAGE } from '../api/client'
import { me, mockFetch, renderApp } from '../test/helpers'

const progress = {
  overall: { total: 26, learned: 8, rate: 31 },
  departments: [
    { id: 1, name: '整形外科', total: 12, learned: 3, rate: 25 },
    { id: 2, name: '消化器外科', total: 13, learned: 7, rate: 54 },
    { id: 5, name: 'その他', total: 6, learned: 2, rate: 33 },
  ],
}

function mockApi(progressResponse: { status: number; body?: unknown } = { status: 200, body: progress }) {
  return mockFetch((url) => (url === '/api/progress' ? progressResponse : { status: 200, body: me }))
}

describe('ホーム画面', () => {
  it('全体の学習進捗（習得数 / 器具数、習得率、プログレスバー）を表示する', async () => {
    mockApi()
    renderApp('/')

    expect(await screen.findByText('31％')).toBeInTheDocument()
    expect(screen.getByText('/ 26種類')).toBeInTheDocument()
    expect(screen.getByRole('progressbar', { name: '全体の習得率' })).toHaveAttribute('aria-valuenow', '31')
  })

  it('診療科ごとの学習進捗を、サーバーの順番で表示する', async () => {
    mockApi()
    renderApp('/')

    await screen.findByText('31％')
    const items = screen.getAllByRole('listitem')
    expect(items.map((li) => within(li).getByText(/外科|その他/).textContent)).toEqual(['整形外科', '消化器外科', 'その他'])
    expect(items[1]).toHaveTextContent('7 / 13種類（54％）')
    expect(screen.getByRole('progressbar', { name: '消化器外科の習得率' })).toHaveAttribute('aria-valuenow', '54')
  })

  it('診療科の行は、器具一覧ができるまでリンクにしない', async () => {
    mockApi()
    renderApp('/')

    await screen.findByText('31％')
    expect(screen.getAllByRole('link').map((a) => a.getAttribute('href'))).toEqual(['/', '/profile'])
  })

  it('「すべての器具を見る」は準備中のため押せない', async () => {
    mockApi()
    renderApp('/')

    expect(await screen.findByRole('button', { name: 'すべての器具を見る' })).toBeDisabled()
    expect(screen.getByText('器具一覧は準備中です')).toBeInTheDocument()
  })

  it('進捗を取得できないときは通信エラーを表示する', async () => {
    mockApi({ status: 500, body: null })
    renderApp('/')

    expect((await screen.findAllByText(NETWORK_ERROR_MESSAGE)).length).toBe(2)
  })
})
