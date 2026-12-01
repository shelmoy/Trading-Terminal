import type { Bar } from 'openalgo-charts'

export interface RenkoV6Event {
  id: number
  day: string
  received: number
  feed_time: number
  size: number
  boundary: 'session' | 'gap' | null
  bricks: [number, number][]
}

interface RenkoV6Response {
  status: 'ready' | 'sizing_unavailable'
  size: number | null
  events: RenkoV6Event[]
}

export function renkoV6Bar(event: RenkoV6Event, brick: [number, number], previousTime: number): Bar {
  // Price updates can produce several bricks at one exchange timestamp.
  const time = Math.max(event.feed_time / 1000, previousTime + 0.0001)
  const open = brick[0] / 100
  const close = brick[1] / 100
  return { time, open, close, high: Math.max(open, close), low: Math.min(open, close) }
}

export async function followRenkoV6(
  instrument: { symbol: string; exchange: string },
  signal: AbortSignal,
  onData: (data: RenkoV6Response) => void,
  onError: (message: string) => void,
  recordOnly = false,
): Promise<void> {
  const params = new URLSearchParams(instrument)
  let after = recordOnly ? Number.MAX_SAFE_INTEGER : 0
  let nextPrepare = 0
  let firstRead = true
  while (!signal.aborted) {
    params.set('after', String(after))
    const prepare = !firstRead && Date.now() >= nextPrepare
    params.set('wait', firstRead || prepare ? '0' : '1')
    params.set('prepare', prepare ? '1' : '0')
    if (params.get('prepare') === '1') nextPrepare = Date.now() + 60_000
    try {
      const response = await fetch('/trading/api/renko-v6?' + params, {
        signal: AbortSignal.any([signal, AbortSignal.timeout(20_000)]),
        headers: { Accept: 'application/json' },
      })
      if (response.status === 400 || response.status === 401) {
        onError(response.status === 400 ? 'V6 pilot is available on NIFTY and SENSEX spot with FYERS and Kotak.' : 'Sign in to load V6.')
        return
      }
      if (!response.ok) throw new Error('V6 feed unavailable')
      const data = (await response.json()) as RenkoV6Response
      if (signal.aborted) return
      onData(data)
      after = data.events.at(-1)?.id ?? after
      const initial = firstRead
      firstRead = false
      if (initial || data.status === 'ready') continue
    } catch {
      if (signal.aborted) return
      onError('V6 connection interrupted. Reconnecting…')
    }
    await new Promise((resolve) => setTimeout(resolve, 2000))
  }
}
