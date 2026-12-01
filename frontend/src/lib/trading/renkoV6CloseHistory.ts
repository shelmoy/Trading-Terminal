import type { Bar } from 'openalgo-charts'
import { candleSessionAnchor, isTradingSessionOpenForCandles } from './sessionHours'

export type RenkoV6HistoryRange = '1D' | '5D' | '1M'

export interface HistoryCandle {
  timestamp: number
  high: number
  low: number
  close: number
}

const STEP = 300
const DAY = 86_400
const IST = 19_800
const ATR_PERIOD = 14

export function renkoV6HistoryDate(time: number): string {
  return new Date((time + IST) * 1000).toISOString().slice(0, 10)
}

export function renkoV6CloseHistory(
  candles: readonly HistoryCandle[],
  exchange: string,
  range: RenkoV6HistoryRange,
  now: number,
): Bar[] {
  const sessions = new Map<number, Map<number, { high: number; low: number; close: number }>>()
  for (const bar of candles) {
    const stamp = Number(bar.timestamp)
    const time = stamp > 10_000_000_000 ? stamp / 1000 : stamp
    const high = Math.round(Number(bar.high) * 100)
    const low = Math.round(Number(bar.low) * 100)
    const close = Math.round(Number(bar.close) * 100)
    if (!Number.isFinite(time) || time <= 0 || time + STEP > now ||
        ![high, low, close].every(Number.isFinite) || !(0 < low && low <= close && close <= high) ||
        !isTradingSessionOpenForCandles(exchange, time) ||
        !isTradingSessionOpenForCandles(exchange, time + STEP - 1)) continue
    const anchor = candleSessionAnchor(exchange, time)
    if (time < anchor || (time - anchor) % STEP !== 0) continue
    let session = sessions.get(anchor)
    if (!session) {
      session = new Map()
      sessions.set(anchor, session)
    }
    session.set(time, { high, low, close })
  }

  const keys = [...sessions.keys()].sort((a, b) => a - b)
  const monthStart = candleSessionAnchor(exchange, now - 30 * DAY)
  const rangeStart = range === '1M' ? monthStart : (keys.at(range === '1D' ? -1 : -5) ?? keys[0])
  const bricks: Bar[] = []
  let size = 0
  for (const day of keys) {
    const candles = [...sessions.get(day)!].sort(([a], [b]) => a - b)
    let time = -Infinity
    let level = 0
    let previousClose = 0
    let direction = 0
    let atr = 0
    let samples = 0
    for (const [stamp, bar] of candles) {
      const contiguous = stamp - time === STEP
      if (!contiguous) {
        // Open each observed segment at its first close and leave missing bars alone.
        level = bar.close
        direction = 0
        atr = 0
        samples = 0
      } else if (day >= rangeStart && size > 0) {
        const movement = Math.sign(bar.close - level)
        const boxes = Math.floor(Math.abs(bar.close - level) / size)
        const reversing = direction !== 0 && movement !== direction
        const first = reversing ? 1 : 0
        if (boxes > first && boxes <= 200) {
          for (let box = first; box < boxes; box++) {
            const open = (level + movement * box * size) / 100
            const close = (level + movement * (box + 1) * size) / 100
            bricks.push({ time: stamp + STEP + (box - first) * 0.0001, open, close, high: Math.max(open, close), low: Math.min(open, close) })
          }
          level += movement * boxes * size
          direction = movement
        }
      }
      const spread = contiguous
        ? Math.max(bar.high - bar.low, Math.abs(bar.high - previousClose), Math.abs(bar.low - previousClose))
        : bar.high - bar.low
      atr = samples < ATR_PERIOD
        ? (atr * samples + spread) / (samples + 1)
        : (atr * (ATR_PERIOD - 1) + spread) / ATR_PERIOD
      samples += 1
      time = stamp
      previousClose = bar.close
    }
    size = samples >= ATR_PERIOD ? Math.round(atr) : 0
  }
  return bricks
}
