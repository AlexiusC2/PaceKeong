const INTERVALS_BASE_URL = 'https://intervals.icu/api/v1';

export interface IntervalsAthlete {
  id: string;
  name?: string;
  restingHR?: number;
  max_hr?: number;
}

export interface IntervalsActivity {
  id: string;
  start_date_local: string;
  start_date?: string;
  name?: string;
  type: string;
  distance?: number;
  moving_time?: number;
  elapsed_time?: number;
  average_heartrate?: number;
  max_heartrate?: number;
  average_cadence?: number;
  total_elevation_gain?: number;
  decoupling?: number;
  icu_training_load?: number;
  icu_hr_zone_times?: number[];
  feel?: number;
  icu_rpe?: number;
}

export interface IntervalsStreamEntry {
  type: string;
  data: unknown[];
}

export interface IntervalsWellness {
  id: string; // YYYY-MM-DD
  restingHR?: number;
  hrv?: number;
  sleepSecs?: number;
  sleepScore?: number;
  vo2max?: number;
  steps?: number;
  ctl?: number;
  atl?: number;
}

function buildAuthHeader(apiKey: string): string {
  // Intervals.icu Personal API uses HTTP Basic Auth with literal username "API_KEY".
  return `Basic ${btoa(`API_KEY:${apiKey}`)}`;
}

async function intervalsGet<T>(path: string, apiKey: string): Promise<T> {
  const res = await fetch(`${INTERVALS_BASE_URL}${path}`, {
    headers: {
      Authorization: buildAuthHeader(apiKey),
      Accept: 'application/json',
    },
  });

  if (res.status === 401 || res.status === 403) {
    throw new IntervalsApiError('Invalid Intervals.icu Athlete ID or API Key.', 401);
  }
  if (!res.ok) {
    throw new IntervalsApiError(`Intervals.icu API request failed (${res.status}).`, 502);
  }
  return (await res.json()) as T;
}

export class IntervalsApiError extends Error {
  constructor(
    message: string,
    public readonly status: number,
  ) {
    super(message);
  }
}

export async function fetchAthleteProfile(athleteId: string, apiKey: string): Promise<IntervalsAthlete> {
  return intervalsGet<IntervalsAthlete>(`/athlete/${encodeURIComponent(athleteId)}`, apiKey);
}

export async function fetchActivities(
  athleteId: string,
  apiKey: string,
  oldestIsoDate: string,
  newestIsoDate: string,
): Promise<IntervalsActivity[]> {
  const qs = new URLSearchParams({ oldest: oldestIsoDate, newest: newestIsoDate });
  return intervalsGet<IntervalsActivity[]>(
    `/athlete/${encodeURIComponent(athleteId)}/activities?${qs.toString()}`,
    apiKey,
  );
}

export async function fetchActivityStreams(
  activityId: string,
  apiKey: string,
): Promise<Record<string, unknown[]>> {
  const types = 'time,distance,heartrate,cadence,altitude,latlng';
  const raw = await intervalsGet<IntervalsStreamEntry[]>(
    `/activity/${encodeURIComponent(activityId)}/streams.json?types=${types}`,
    apiKey,
  );
  const map: Record<string, unknown[]> = {};
  if (Array.isArray(raw)) {
    for (const entry of raw) {
      if (entry?.type && Array.isArray(entry.data)) {
        map[entry.type] = entry.data;
      }
    }
  }
  return map;
}

export async function fetchWellnessLogs(
  athleteId: string,
  apiKey: string,
  oldestIsoDate: string,
  newestIsoDate: string,
): Promise<IntervalsWellness[]> {
  const qs = new URLSearchParams({ oldest: oldestIsoDate, newest: newestIsoDate });
  return intervalsGet<IntervalsWellness[]>(
    `/athlete/${encodeURIComponent(athleteId)}/wellness?${qs.toString()}`,
    apiKey,
  );
}

export interface IntervalsWorkoutEventPayload {
  start_date_local: string; // YYYY-MM-DDT06:00:00
  category: 'WORKOUT';
  type: 'Run';
  name: string;
  description: string;
  external_id?: string;
}

export interface IntervalsWorkoutEventResponse {
  id: number | string;
  name?: string;
  start_date_local?: string;
}

export async function createWorkoutEvent(
  athleteId: string,
  apiKey: string,
  payload: IntervalsWorkoutEventPayload,
): Promise<IntervalsWorkoutEventResponse> {
  const res = await fetch(
    `${INTERVALS_BASE_URL}/athlete/${encodeURIComponent(athleteId)}/events`,
    {
      method: 'POST',
      headers: {
        Authorization: buildAuthHeader(apiKey),
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(payload),
    },
  );

  if (res.status === 401 || res.status === 403) {
    throw new IntervalsApiError('Invalid Intervals.icu Athlete ID or API Key.', 401);
  }
  if (!res.ok) {
    throw new IntervalsApiError(`Intervals.icu workout push failed (${res.status}).`, 502);
  }
  return (await res.json()) as IntervalsWorkoutEventResponse;
}
