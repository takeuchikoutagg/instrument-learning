import { describe, expect, it } from 'vitest'
import { mockFetch } from '../test/helpers'
import { ApiError, NETWORK_ERROR_MESSAGE, apiFetch, errorMessages } from './client'

describe('apiFetch', () => {
  it('POST では CSRF-TOKEN Cookie の値を X-CSRF-Token ヘッダーで送る', async () => {
    document.cookie = 'CSRF-TOKEN=abc%2B123; path=/'
    const fetch = mockFetch(() => ({ status: 200, body: { ok: true } }))

    await apiFetch('/api/session', { method: 'POST', body: { email: 'a@example.com' } })

    const init = fetch.mock.calls[0][1] as RequestInit
    expect((init.headers as Record<string, string>)['X-CSRF-Token']).toBe('abc+123')
    expect(init.body).toBe(JSON.stringify({ email: 'a@example.com' }))
  })

  it('エラーは { errors } を持つ ApiError になる', async () => {
    mockFetch(() => ({ status: 422, body: { errors: { nickname: ['を入力してください'] } } }))

    const error = await apiFetch('/api/registration', { method: 'POST', body: {} }).catch((e: unknown) => e)
    expect(error).toBeInstanceOf(ApiError)
    expect((error as ApiError).status).toBe(422)
    expect(errorMessages(error, { nickname: 'ニックネーム' })).toEqual(['ニックネームを入力してください'])
  })

  it('403（トークンが古い）のときは1回だけやり直す', async () => {
    let count = 0
    const fetch = mockFetch(() => (++count === 1 ? { status: 403, body: { errors: { base: ['x'] } } } : { status: 200, body: {} }))

    await apiFetch('/api/session', { method: 'POST', body: {} })
    expect(fetch).toHaveBeenCalledTimes(2)
  })

  it('サーバーにつながらないときは通信エラーのメッセージ', async () => {
    mockFetch(() => {
      throw new TypeError('Failed to fetch')
    })

    const error = await apiFetch('/api/me').catch((e: unknown) => e)
    expect(errorMessages(error)).toEqual([NETWORK_ERROR_MESSAGE])
  })
})
