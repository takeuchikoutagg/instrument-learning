import { act, fireEvent, screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { describe, expect, it, vi } from 'vitest'
import { me, mockFetch, renderApp } from '../test/helpers'
import { observing, triggerIntersection } from '../test/intersectionObserver'

const departments = [
  { id: 1, name: '整形外科', total: 12, learned: 3, rate: 25 },
  { id: 2, name: '消化器外科', total: 13, learned: 7, rate: 54 },
  { id: 5, name: 'その他', total: 6, learned: 2, rate: 33 },
]
const progress = { overall: { total: 26, learned: 8, rate: 31 }, departments }

function card(id: number, name: string, learned = false) {
  return { id, name, image_url: null, departments: [{ id: 2, name: '消化器外科' }, { id: 5, name: 'その他' }], learned }
}

type Page = { instruments: ReturnType<typeof card>[]; total: number; next_cursor: number | null }

// /api/instruments の呼び出しを記録し、決めた結果を返す
function mockApi(list: (url: URL) => Page = () => ({ instruments: [card(1, 'ペアン鉗子', true), card(2, 'コッヘル鉗子')], total: 2, next_cursor: null })) {
  const listUrls: URL[] = []
  mockFetch((path) => {
    if (path.startsWith('/api/instruments')) {
      const url = new URL(path, 'http://localhost')
      listUrls.push(url)
      return { status: 200, body: list(url) }
    }
    if (path === '/api/progress') return { status: 200, body: progress }
    return { status: 200, body: me }
  })
  return listUrls
}

const lastParams = (urls: URL[]) => urls[urls.length - 1].searchParams
const CARD = /（(習得済み|未習得)）$/

describe('器具一覧画面', () => {
  it('器具のカードと件数を表示する', async () => {
    mockApi()
    renderApp('/instruments')

    const pean = await screen.findByRole('link', { name: 'ペアン鉗子（習得済み）' })
    expect(within(pean).getByText('✓ 習得済み')).toBeInTheDocument()
    expect(within(pean).getByText('消化器外科・その他')).toBeInTheDocument()
    expect(within(pean).getByRole('presentation', { hidden: true })).toHaveAttribute('src', expect.stringContaining('data:image/svg+xml'))
    expect(screen.getByRole('link', { name: 'コッヘル鉗子（未習得）' })).toBeInTheDocument()
    expect(screen.getByText('2種類')).toBeInTheDocument()
  })

  it('カードは器具詳細へのリンク', async () => {
    mockApi()
    renderApp('/instruments')

    expect(await screen.findByRole('link', { name: 'コッヘル鉗子（未習得）' })).toHaveAttribute('href', '/instruments/2')
  })

  it('習得状況を切り替えると、status 付きで API を呼び、URL も変わる', async () => {
    const urls = mockApi()
    renderApp('/instruments')
    await screen.findByText('2種類')

    await userEvent.click(screen.getByRole('radio', { name: '未習得' }))

    await waitFor(() => expect(lastParams(urls).get('status')).toBe('unlearned'))
    expect(screen.getByTestId('path')).toHaveTextContent('/instruments?status=unlearned')
  })

  it('診療科のシートで2つ選ぶと、department_ids[] が2つ付き、チップが表示される。× で外せる', async () => {
    const urls = mockApi()
    renderApp('/instruments')
    await screen.findByText('2種類')

    await userEvent.click(screen.getByRole('button', { name: /^診療科/ }))
    const sheet = screen.getByRole('dialog', { name: '診療科で絞り込む' })
    expect(within(sheet).getByText('13種類')).toBeInTheDocument()
    await userEvent.click(within(sheet).getByRole('checkbox', { name: /その他/ }))
    await userEvent.click(within(sheet).getByRole('checkbox', { name: /整形外科/ }))
    await userEvent.click(within(sheet).getByRole('button', { name: 'この条件で表示' }))

    await waitFor(() => expect(lastParams(urls).getAll('department_ids[]')).toEqual(['1', '5']))
    expect(screen.getByTestId('path')).toHaveTextContent('/instruments?dept=1%2C5')
    expect(screen.getByRole('button', { name: '診療科（2） ▾' })).toBeInTheDocument()

    await userEvent.click(screen.getByRole('button', { name: '整形外科の絞り込みを外す' }))
    await waitFor(() => expect(lastParams(urls).getAll('department_ids[]')).toEqual(['5']))
  })

  it('URL の条件で開くと、その条件で表示される。「条件をクリア」で元に戻る', async () => {
    const urls = mockApi()
    renderApp('/instruments?dept=2&status=learned&q=ペア')

    await screen.findByText('2種類')
    expect(lastParams(urls).getAll('department_ids[]')).toEqual(['2'])
    expect(lastParams(urls).get('status')).toBe('learned')
    expect(lastParams(urls).get('q')).toBe('ペア')
    expect(screen.getByRole('radio', { name: '習得済み' })).toBeChecked()
    expect(screen.getByRole('searchbox')).toHaveValue('ペア')
    expect(await screen.findByRole('button', { name: '消化器外科の絞り込みを外す' })).toBeInTheDocument()

    await userEvent.click(screen.getByRole('button', { name: '条件をクリア' }))
    await waitFor(() => expect(screen.getByTestId('path')).toHaveTextContent(/^\/instruments$/))
    expect(screen.getByRole('searchbox')).toHaveValue('')
    expect(screen.queryByRole('button', { name: '条件をクリア' })).not.toBeInTheDocument()
  })

  it('日本語の変換中は検索せず、確定してから検索する', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true })
    try {
      const urls = mockApi()
      renderApp('/instruments')
      await screen.findByText('2種類')
      const input = screen.getByRole('searchbox')
      const before = urls.length

      // ブラウザと同じように、入力欄の値を変えて input イベントを送る
      const type = (value: string, isComposing: boolean) => {
        const setValue = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value')!.set!
        setValue.call(input, value)
        input.dispatchEvent(new InputEvent('input', { bubbles: true, isComposing }))
      }

      // 変換中（「ぺあ」と入力して、まだ確定していない）は検索しない
      fireEvent.compositionStart(input)
      act(() => type('ぺあ', true))
      await act(() => vi.advanceTimersByTimeAsync(500))
      expect(urls.length).toBe(before)
      expect(input).toHaveValue('ぺあ')

      // 「ペア」に変換して確定すると、検索する
      act(() => type('ペア', true))
      fireEvent.compositionEnd(input)
      await act(() => vi.advanceTimersByTimeAsync(300))

      await waitFor(() => expect(lastParams(urls).get('q')).toBe('ペア'))
    } finally {
      vi.useRealTimers()
    }
  })

  it('条件に合う器具がなければメッセージを表示する', async () => {
    mockApi(() => ({ instruments: [], total: 0, next_cursor: null }))
    renderApp('/instruments?q=xyz')

    expect(await screen.findByText('条件に合う器具がありません')).toBeInTheDocument()
    expect(screen.getByText('0種類')).toBeInTheDocument()
  })

  it('一番下が見えたら after 付きで続きを読み込み、カードが増える。続きがなければ読み込まない', async () => {
    const page1 = Array.from({ length: 30 }, (_, n) => card(n + 1, `器具${n + 1}`))
    const page2 = Array.from({ length: 5 }, (_, n) => card(n + 31, `器具${n + 31}`))
    const urls = mockApi((url) =>
      url.searchParams.get('after') === '30'
        ? { instruments: page2, total: 35, next_cursor: null }
        : { instruments: page1, total: 35, next_cursor: 30 },
    )
    renderApp('/instruments')

    expect(await screen.findAllByRole('link', { name: CARD })).toHaveLength(30)
    expect(screen.getByText('35種類')).toBeInTheDocument()

    const end = screen.getByTestId('list-end')
    act(() => triggerIntersection(end))

    await waitFor(() => expect(screen.getAllByRole('link', { name: CARD })).toHaveLength(35))
    expect(lastParams(urls).get('after')).toBe('30')
    expect(observing(screen.getByTestId('list-end'))).toBe(false)
  })
})

describe('器具一覧の配置（2026-12-06 変更）', () => {
  it('「編集」はヘッダーではなく件数の行にあり、「条件をクリア」は絞り込みの行にある', async () => {
    mockApi()
    renderApp('/instruments?dept=2')

    const count = await screen.findByText('2種類')
    const edit = screen.getByRole('button', { name: '編集' })
    expect(screen.getByRole('banner')).not.toContainElement(edit)
    expect(count.parentElement).toContainElement(edit)

    const clear = screen.getByRole('button', { name: '条件をクリア' })
    expect(clear.parentElement).toContainElement(screen.getByRole('button', { name: /^診療科/ }))
    expect(count.parentElement).not.toContainElement(clear)
  })
})
