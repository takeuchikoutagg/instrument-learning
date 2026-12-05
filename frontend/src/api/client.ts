// API の呼び出し。CSRF トークンを付け、エラーを画面で使える形にする（設計5-1、10章）

export type ApiErrors = Record<string, string[]>

export const NETWORK_ERROR_MESSAGE = '通信に失敗しました。時間をおいてお試しください'

export class ApiError extends Error {
  readonly status: number
  readonly errors: ApiErrors

  constructor(status: number, errors: ApiErrors) {
    super(Object.values(errors).flat().join('\n') || `HTTP ${status}`)
    this.name = 'ApiError'
    this.status = status
    this.errors = errors
  }
}

type RequestOptions = {
  method?: 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE'
  body?: unknown
}

// サーバーは毎回のレスポンスで CSRF-TOKEN Cookie にトークンを入れる。画面はそれをヘッダーで送り返す
export function readCsrfToken(): string | undefined {
  const match = document.cookie.match(/(?:^|;\s*)CSRF-TOKEN=([^;]*)/)
  return match ? decodeURIComponent(match[1]) : undefined
}

async function send(path: string, { method = 'GET', body }: RequestOptions): Promise<Response> {
  const headers: Record<string, string> = { Accept: 'application/json' }
  // ファイルを送るとき（FormData）は、ブラウザが multipart/form-data の Content-Type を付ける
  const isForm = body instanceof FormData
  if (body !== undefined && !isForm) headers['Content-Type'] = 'application/json'
  if (method !== 'GET') {
    const token = readCsrfToken()
    if (token) headers['X-CSRF-Token'] = token
  }

  try {
    return await fetch(path, {
      method,
      headers,
      credentials: 'same-origin',
      body: body === undefined ? undefined : isForm ? body : JSON.stringify(body),
    })
  } catch {
    throw new ApiError(0, { base: [NETWORK_ERROR_MESSAGE] })
  }
}

export async function apiFetch<T>(path: string, options: RequestOptions = {}): Promise<T> {
  let response = await send(path, options)

  // トークンが古いとき（403）は、レスポンスで新しいトークンが届いているので1回だけやり直す
  if (response.status === 403 && (options.method ?? 'GET') !== 'GET') {
    response = await send(path, options)
  }

  if (response.status === 204) return undefined as T

  const data: unknown = await response.json().catch(() => null)
  if (!response.ok) {
    const errors = (data as { errors?: ApiErrors } | null)?.errors ?? { base: [NETWORK_ERROR_MESSAGE] }
    throw new ApiError(response.status, errors)
  }
  return data as T
}

// { nickname: ["は20文字以内で入力してください"] } → ["ニックネームは20文字以内で入力してください"]
export function errorMessages(error: unknown, labels: Record<string, string> = {}): string[] {
  if (!(error instanceof ApiError)) return [NETWORK_ERROR_MESSAGE]
  return Object.entries(error.errors).flatMap(([field, messages]) =>
    messages.map((message) => (field === 'base' ? message : `${labels[field] ?? ''}${message}`)),
  )
}
