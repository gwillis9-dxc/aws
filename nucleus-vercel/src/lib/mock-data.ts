export type Severity = 'CRITICAL' | 'HIGH' | 'MEDIUM' | 'LOW'
export type Status = 'healthy' | 'degraded' | 'down'
export type PipelineStage = 'Source' | 'Build' | 'SecurityScan' | 'Approve' | 'Deploy'
export type PipelineStatus = 'succeeded' | 'in_progress' | 'failed' | 'pending'

export interface Event {
  id: string
  timestamp: string
  service: string
  severity: Severity
  message: string
  resolved: boolean
}

export interface Service {
  name: string
  status: Status
  cpu: number
  memory: number
  replicas: number
  latencyMs: number
}

export interface MetricPoint {
  time: string
  cpu: number
  memory: number
  errors: number
  requests: number
}

export interface PipelineRun {
  id: string
  commit: string
  author: string
  branch: string
  startedAt: string
  stages: { name: PipelineStage; status: PipelineStatus; durationS: number }[]
}

// ── Services ──────────────────────────────────────────────────────────────────

export const services: Service[] = [
  { name: 'nucleus-core',   status: 'healthy',  cpu: 34, memory: 51, replicas: 3, latencyMs: 42  },
  { name: 'nucleus-api',    status: 'healthy',  cpu: 28, memory: 44, replicas: 3, latencyMs: 18  },
  { name: 'nucleus-ui',     status: 'healthy',  cpu: 12, memory: 22, replicas: 2, latencyMs: 8   },
  { name: 'nucleus-worker', status: 'degraded', cpu: 78, memory: 82, replicas: 2, latencyMs: 210 },
  { name: 'nucleus-agent',  status: 'healthy',  cpu: 19, memory: 31, replicas: 2, latencyMs: 55  },
]

// ── Events ────────────────────────────────────────────────────────────────────

export const events: Event[] = [
  { id: 'e1', timestamp: '2026-03-28T08:42:11Z', service: 'nucleus-worker', severity: 'HIGH',     message: 'Memory utilisation exceeded 80% threshold — auto-remediation triggered', resolved: true  },
  { id: 'e2', timestamp: '2026-03-28T08:38:05Z', service: 'nucleus-api',    severity: 'LOW',      message: 'Deployment nucleus-api:v1.4.2 rolled out successfully',               resolved: true  },
  { id: 'e3', timestamp: '2026-03-28T08:21:33Z', service: 'nucleus-core',   severity: 'MEDIUM',   message: 'Aurora read replica lag > 500 ms — monitoring',                      resolved: false },
  { id: 'e4', timestamp: '2026-03-28T07:55:00Z', service: 'nucleus-worker', severity: 'CRITICAL', message: 'CrashLoopBackOff detected — Lambda auto-remediation restarted pod',  resolved: true  },
  { id: 'e5', timestamp: '2026-03-28T07:01:12Z', service: 'nucleus-agent',  severity: 'LOW',      message: 'Nightly compliance report generated and stored in S3',               resolved: true  },
  { id: 'e6', timestamp: '2026-03-28T06:00:00Z', service: 'nucleus-core',   severity: 'LOW',      message: 'Hourly health check — all systems nominal',                          resolved: true  },
  { id: 'e7', timestamp: '2026-03-28T05:12:44Z', service: 'nucleus-api',    severity: 'MEDIUM',   message: 'API error rate spiked to 2.4% — below alarm threshold',              resolved: true  },
  { id: 'e8', timestamp: '2026-03-28T01:00:03Z', service: 'nucleus-core',   severity: 'LOW',      message: 'Security Hub daily scan complete — 0 critical findings',             resolved: true  },
]

// ── Metrics (last 12 hours) ───────────────────────────────────────────────────

export const metrics: MetricPoint[] = [
  { time: '20:00', cpu: 28, memory: 42, errors: 0,  requests: 340 },
  { time: '21:00', cpu: 31, memory: 44, errors: 1,  requests: 290 },
  { time: '22:00', cpu: 26, memory: 43, errors: 0,  requests: 210 },
  { time: '23:00', cpu: 22, memory: 40, errors: 0,  requests: 150 },
  { time: '00:00', cpu: 18, memory: 38, errors: 0,  requests: 90  },
  { time: '01:00', cpu: 17, memory: 37, errors: 0,  requests: 75  },
  { time: '02:00', cpu: 16, memory: 37, errors: 0,  requests: 68  },
  { time: '03:00', cpu: 15, memory: 36, errors: 0,  requests: 62  },
  { time: '04:00', cpu: 16, memory: 36, errors: 0,  requests: 70  },
  { time: '05:00', cpu: 19, memory: 38, errors: 0,  requests: 110 },
  { time: '06:00', cpu: 24, memory: 41, errors: 0,  requests: 190 },
  { time: '07:00', cpu: 58, memory: 71, errors: 4,  requests: 380 },
  { time: '08:00', cpu: 34, memory: 51, errors: 1,  requests: 460 },
]

// ── Pipeline ──────────────────────────────────────────────────────────────────

export const pipelineRuns: PipelineRun[] = [
  {
    id: 'run-042',
    commit: 'a3f8c12',
    author: 'nucleus-team',
    branch: 'main',
    startedAt: '2026-03-28T08:30:00Z',
    stages: [
      { name: 'Source',       status: 'succeeded',   durationS: 4   },
      { name: 'Build',        status: 'succeeded',   durationS: 187 },
      { name: 'SecurityScan', status: 'succeeded',   durationS: 94  },
      { name: 'Approve',      status: 'succeeded',   durationS: 180 },
      { name: 'Deploy',       status: 'in_progress', durationS: 0   },
    ],
  },
  {
    id: 'run-041',
    commit: 'b9d2e55',
    author: 'nucleus-team',
    branch: 'main',
    startedAt: '2026-03-28T06:10:00Z',
    stages: [
      { name: 'Source',       status: 'succeeded', durationS: 3   },
      { name: 'Build',        status: 'succeeded', durationS: 201 },
      { name: 'SecurityScan', status: 'succeeded', durationS: 88  },
      { name: 'Approve',      status: 'succeeded', durationS: 240 },
      { name: 'Deploy',       status: 'succeeded', durationS: 143 },
    ],
  },
  {
    id: 'run-040',
    commit: 'c1a7f89',
    author: 'nucleus-team',
    branch: 'main',
    startedAt: '2026-03-27T14:22:00Z',
    stages: [
      { name: 'Source',       status: 'succeeded', durationS: 3  },
      { name: 'Build',        status: 'succeeded', durationS: 195 },
      { name: 'SecurityScan', status: 'failed',    durationS: 61  },
      { name: 'Approve',      status: 'pending',   durationS: 0   },
      { name: 'Deploy',       status: 'pending',   durationS: 0   },
    ],
  },
]

// ── Security summary ──────────────────────────────────────────────────────────

export const securitySummary = {
  securityHubFindings: { critical: 0, high: 2, medium: 7, low: 14 },
  guardDutyThreats: 0,
  configCompliance: 96,
  wafBlockedLast24h: 1243,
}
