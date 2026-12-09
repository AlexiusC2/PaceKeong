export interface KmSplit {
  km: number;
  duration_sec: number;
  pace_sec_km: number;
  avg_hr: number | null;
  avg_cadence: number | null;
  elevation_delta_m: number | null;
  flag: 'steady' | 'surge' | 'run_walk' | null;
}

export interface RunAnomaly {
  type: 'high_cardiac_drift' | 'pace_surge' | 'run_walk_drop';
  km?: number;
  value: number;
  message: string;
}

export interface AnalyzedRun {
  splits: KmSplit[];
  anomalies: RunAnomaly[];
  cardiacDriftPct: number | null;
  routePolyline: string | null;
}

function encodeSignedNumber(num: number): string {
  let sgnNum = num << 1;
  if (num < 0) sgnNum = ~sgnNum;
  let encoded = '';
  while (sgnNum >= 0x20) {
    encoded += String.fromCharCode((0x20 | (sgnNum & 0x1f)) + 63);
    sgnNum >>= 5;
  }
  encoded += String.fromCharCode(sgnNum + 63);
  return encoded;
}

/**
 * Downsamples and encodes a [lat, lng] stream into a compact Google Polyline
 * string suitable for Run Share Studio vector rendering.
 */
export function encodePolyline(latlng: unknown[] | undefined, maxPoints = 220): string | null {
  if (!Array.isArray(latlng) || latlng.length < 2) return null;

  const valid: [number, number][] = [];
  for (const pt of latlng) {
    if (Array.isArray(pt) && typeof pt[0] === 'number' && typeof pt[1] === 'number') {
      valid.push([pt[0], pt[1]]);
    }
  }
  if (valid.length < 2) return null;

  const step = Math.max(1, Math.floor(valid.length / maxPoints));
  let lastLat = 0;
  let lastLng = 0;
  let result = '';

  for (let i = 0; i < valid.length; i += step) {
    const lat = Math.round(valid[i][0] * 1e5);
    const lng = Math.round(valid[i][1] * 1e5);
    result += encodeSignedNumber(lat - lastLat);
    result += encodeSignedNumber(lng - lastLng);
    lastLat = lat;
    lastLng = lng;
  }

  // Always include the final point so route end markers stay accurate.
  const end = valid[valid.length - 1];
  const endLat = Math.round(end[0] * 1e5);
  const endLng = Math.round(end[1] * 1e5);
  if (endLat !== lastLat || endLng !== lastLng) {
    result += encodeSignedNumber(endLat - lastLat);
    result += encodeSignedNumber(endLng - lastLng);
  }

  return result;
}

function normalizeRunningCadence(raw: number): number {
  // Some watches report half-cadence (single foot ~85); normalize to full spm (~170).
  return raw > 40 && raw < 120 ? raw * 2 : raw;
}

export function analyzeRunStreams(
  streams: Record<string, unknown[]>,
  fallbackDecouplingPct?: number,
): AnalyzedRun {
  const time = (streams.time ?? []) as number[];
  const distance = (streams.distance ?? []) as number[];
  const hr = (streams.heartrate ?? []) as (number | null)[];
  const cadence = (streams.cadence ?? []) as (number | null)[];
  const altitude = (streams.altitude ?? []) as (number | null)[];

  const routePolyline = encodePolyline(streams.latlng);
  const splits: KmSplit[] = [];
  const anomalies: RunAnomaly[] = [];

  if (time.length >= 2 && distance.length === time.length) {
    let kmIndex = 1;
    let segStartIdx = 0;

    for (let i = 1; i < distance.length; i++) {
      const distM = distance[i];
      if (typeof distM !== 'number') continue;

      if (distM >= kmIndex * 1000) {
        const dt = Math.max(1, (time[i] ?? 0) - (time[segStartIdx] ?? 0));
        const dd = Math.max(1, distM - (distance[segStartIdx] ?? 0));
        const paceSecKm = Math.round((dt / dd) * 1000);

        let hrSum = 0;
        let hrCount = 0;
        let cadSum = 0;
        let cadCount = 0;
        for (let j = segStartIdx; j <= i; j++) {
          const h = hr[j];
          if (typeof h === 'number' && h > 40) {
            hrSum += h;
            hrCount++;
          }
          const c = cadence[j];
          if (typeof c === 'number' && c > 30) {
            cadSum += normalizeRunningCadence(c);
            cadCount++;
          }
        }

        const altStart = altitude[segStartIdx];
        const altEnd = altitude[i];
        const elevDelta =
          typeof altStart === 'number' && typeof altEnd === 'number'
            ? Math.round((altEnd - altStart) * 10) / 10
            : null;

        splits.push({
          km: kmIndex,
          duration_sec: Math.round(dt),
          pace_sec_km: paceSecKm,
          avg_hr: hrCount > 0 ? Math.round(hrSum / hrCount) : null,
          avg_cadence: cadCount > 0 ? Math.round(cadSum / cadCount) : null,
          elevation_delta_m: elevDelta,
          flag: 'steady',
        });

        segStartIdx = i;
        kmIndex++;
      }
    }
  }

  // Detect pace surges (>10% faster than average) and run-walk cadence drops (>12 spm vs early baseline).
  if (splits.length >= 3) {
    const avgPace = splits.reduce((acc, s) => acc + s.pace_sec_km, 0) / splits.length;
    const earlyCadences = splits
      .slice(0, Math.min(5, splits.length))
      .map((s) => s.avg_cadence)
      .filter((c): c is number => c !== null);
    const baselineCadence =
      earlyCadences.length > 0
        ? earlyCadences.reduce((acc, c) => acc + c, 0) / earlyCadences.length
        : null;

    for (const s of splits) {
      if (s.pace_sec_km < avgPace * 0.9) {
        s.flag = 'surge';
        anomalies.push({
          type: 'pace_surge',
          km: s.km,
          value: s.pace_sec_km,
          message: `KM ${s.km} was >10% faster than average pace.`,
        });
      } else if (baselineCadence !== null && s.avg_cadence !== null && baselineCadence - s.avg_cadence >= 12) {
        s.flag = 'run_walk';
        anomalies.push({
          type: 'run_walk_drop',
          km: s.km,
          value: s.avg_cadence,
          message: `Cadence dropped to ${s.avg_cadence} spm at KM ${s.km} (possible walk break).`,
        });
      }
    }
  }

  // Cardiac drift: prefer Intervals.icu decoupling when available; otherwise compute 1st-half vs 2nd-half EF ratio.
  let cardiacDriftPct: number | null =
    typeof fallbackDecouplingPct === 'number' && Number.isFinite(fallbackDecouplingPct)
      ? Math.round(fallbackDecouplingPct * 100) / 100
      : null;

  if (cardiacDriftPct === null && splits.length >= 4) {
    const mid = Math.floor(splits.length / 2);
    const first = splits.slice(0, mid).filter((s) => s.avg_hr !== null);
    const second = splits.slice(mid).filter((s) => s.avg_hr !== null);
    if (first.length > 0 && second.length > 0) {
      const ef1 = first.reduce((acc, s) => acc + (1000 / s.pace_sec_km) / (s.avg_hr as number), 0) / first.length;
      const ef2 = second.reduce((acc, s) => acc + (1000 / s.pace_sec_km) / (s.avg_hr as number), 0) / second.length;
      if (ef1 > 0) {
        cardiacDriftPct = Math.round(((ef1 - ef2) / ef1) * 10000) / 100;
      }
    }
  }

  if (cardiacDriftPct !== null && cardiacDriftPct >= 8.0) {
    anomalies.push({
      type: 'high_cardiac_drift',
      value: cardiacDriftPct,
      message: `High cardiac drift (+${cardiacDriftPct.toFixed(1)}%) indicates aerobic fatigue or hydration need.`,
    });
  }

  return { splits, anomalies, cardiacDriftPct, routePolyline };
}
