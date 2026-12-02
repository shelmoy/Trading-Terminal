// Independent Renko Supertrend for OpenAlgo. Uses completed source bars.
export default function ({ registerIndicator, withAlpha }) {
  const bull = '#008000'
  const bear = '#ff0000'
  const trendColor = ({ values, index, settings }) => values.direction[index] === 1 ? settings.bullColor ?? bull : settings.bearColor ?? bear

  function wilder(length) {
    let count = 0
    let value = 0
    return (sample) => {
      count += 1
      value += (sample - value) / Math.min(count, length)
      return count >= length ? value : null
    }
  }

  const def = {
    id: 'oa-adaptive-renko-supertrend',
    name: 'Adaptive Renko Supertrend',
    category: 'Trend',
    placement: 'onchart',
    inputs: [
      { key: 'atrLength', label: 'ATR Length', type: 'number', default: 14, min: 1, max: 200, step: 1 },
      { key: 'factor', label: 'Base Factor', type: 'number', default: 3, min: 0.1, max: 50, step: 0.1 },
      { key: 'autoSize', label: 'Auto Brick Size', type: 'boolean', default: true },
      { key: 'brickSize', label: 'Manual Brick Size', type: 'number', default: 10, min: 0.00001, step: 0.05 },
      { key: 'adxFilter', label: 'Choppy Filter (ADX)', type: 'boolean', default: false },
      { key: 'adxThreshold', label: 'ADX Threshold', type: 'number', default: 15, min: 0, max: 100, step: 1 },
      { key: 'showBull', label: 'Show BULL', type: 'boolean', default: true, group: 'Display' },
      { key: 'showBear', label: 'Show BEAR', type: 'boolean', default: true, group: 'Display' },
      { key: 'showFill', label: 'Trend Fill', type: 'boolean', default: true, group: 'Display' },
      { key: 'bullColor', label: 'Bull Line and Fill', type: 'color', default: bull, group: 'Display' },
      { key: 'bearColor', label: 'Bear Line and Fill', type: 'color', default: bear, group: 'Display' },
      { key: 'bullLabel', label: 'BULL Label Color', type: 'color', default: '#008427', group: 'Display' },
      { key: 'bearLabel', label: 'BEAR Label Color', type: 'color', default: '#ff5000', group: 'Display' },
    ],
    plots: [
      { key: 'trail', type: 'line', title: 'Supertrend Line', colorBy: trendColor, style: { color: bull, lineWidth: 2 } },
      { key: 'priceReference', type: 'line', title: 'Close (fill ref)', style: { visible: false, color: 'transparent', priceLineVisible: false, lastValueVisible: false } },
    ],
    fills: [{
      between: ['trail', 'priceReference'],
      opacity: 1,
      colorBy: (context) => withAlpha(trendColor(context), 0.12),
    }],
    calc(bars, settings, _store, context) {
      const count = bars.length
      const trail = Array(count).fill(null)
      const priceReference = Array(count).fill(null)
      const direction = Array(count).fill(null)
      const flip = Array(count).fill(null)
      const length = Math.max(1, Math.min(200, Math.floor(Number(settings.atrLength) || 14)))
      const factor = Math.max(0.1, Math.min(50, Number(settings.factor) || 3))
      const minMove = Number(context?.tickSize) > 0 ? Number(context.tickSize) : 0.00001
      const manualSize = Math.max(minMove, Number(settings.brickSize) || 10)
      const threshold = Math.max(0, Math.min(100, Number(settings.adxThreshold ?? 15)))
      const smoothRange = wilder(length)
      const smoothPlus = wilder(length)
      const smoothMinus = wilder(length)
      const smoothDx = wilder(length)
      let brickClose
      let upper
      let lower
      let trend
      let previousClose
      // Process the previous bar. The newest bar can update without changing a confirmed signal.
      for (let i = 1; i < count; i++) {
        const { high, low, close } = bars[i - 1]
        const prior = bars[i - 2]
        const tr = prior ? Math.max(high - low, Math.abs(high - prior.close), Math.abs(low - prior.close)) : high - low
        const up = prior ? high - prior.high : 0
        const down = prior ? prior.low - low : 0
        const atr = smoothRange(tr)
        const plus = smoothPlus(up > Math.max(down, 0) ? up : 0)
        const minus = smoothMinus(down > Math.max(up, 0) ? down : 0)
        if (atr === null || plus === null || minus === null) continue
        const total = plus + minus
        const adx = smoothDx(total > 0 ? 100 * Math.abs(plus - minus) / total : 0)
        const size = settings.autoSize !== false ? Math.max(minMove, Math.round(atr / minMove) * minMove) : manualSize
        brickClose ??= close
        const difference = close - brickClose
        brickClose += Math.trunc(difference / size) * size

        const width = factor * Math.max(minMove, atr)
        const candidateUpper = brickClose + width
        const candidateLower = brickClose - width
        const priorUpper = upper ?? candidateUpper
        const priorLower = lower ?? candidateLower
        upper = candidateUpper < priorUpper || previousClose > priorUpper ? candidateUpper : priorUpper
        lower = candidateLower > priorLower || previousClose < priorLower ? candidateLower : priorLower
        const next = trend === -1 ? (close > priorUpper ? 1 : -1) : (close < priorLower ? -1 : 1)
        const mayFlip = !settings.adxFilter || (adx !== null && adx >= threshold)
        if (trend !== undefined && next !== trend && mayFlip) flip[i] = next
        trend = trend === undefined ? (close >= (prior?.close ?? close) ? 1 : -1) : mayFlip ? next : trend
        trail[i] = trend === 1 ? lower : upper
        direction[i] = trend
        if (settings.showFill !== false) priceReference[i] = close
        previousClose = close
      }
      return { trail, priceReference, direction, flip }
    },
    markers({ bars, values, settings }) {
      const marks = []
      for (let i = 0; i < bars.length; i++) {
        const up = values.flip[i] === 1
        if (!up && values.flip[i] !== -1) continue
        if ((up ? settings.showBull : settings.showBear) === false) continue
        marks.push({
          time: bars[i].time, position: 'atPrice', price: up ? bars[i - 1].low : bars[i - 1].high,
          shape: up ? 'labelUp' : 'labelDown', size: 'small',
          text: up ? 'BULL' : 'BEAR', color: up ? (settings.bullLabel ?? '#008427') : (settings.bearLabel ?? '#ff5000'),
        })
      }
      return marks
    },
  }
  registerIndicator(def)
}
