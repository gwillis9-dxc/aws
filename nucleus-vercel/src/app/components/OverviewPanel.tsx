'use client'
import { Activity, Server, Shield, GitBranch, AlertTriangle, CheckCircle } from 'lucide-react'
import {
  AreaChart, Area, XAxis, YAxis, CartesianGrid, Tooltip, ResponsiveContainer, Legend
} from 'recharts'
import StatCard from './StatCard'
import SeverityBadge from './SeverityBadge'
import { services, metrics, events } from '@/lib/mock-data'

export default function OverviewPanel() {
  const healthy  = services.filter(s => s.status === 'healthy').length
  const degraded = services.filter(s => s.status === 'degraded').length
  const openEvents = events.filter(e => !e.resolved)

  return (
    <div className="space-y-6">
      {/* Stat row */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard label="Services Healthy"  value={`${healthy}/${services.length}`} icon={Server}        color="green"  sub={degraded ? `${degraded} degraded` : 'All nominal'} />
        <StatCard label="Open Incidents"    value={openEvents.length}               icon={AlertTriangle} color={openEvents.length > 0 ? 'yellow' : 'green'} sub="last 24 h" />
        <StatCard label="EKS Cluster CPU"   value="34%"                             icon={Activity}      color="blue"   sub="3 × m5.xlarge" />
        <StatCard label="Pipeline Runs"     value="42"                              icon={GitBranch}     color="purple" sub="this week" />
      </div>

      {/* Charts */}
      <div className="grid grid-cols-1 xl:grid-cols-2 gap-4">
        <div className="bg-gray-900 border border-gray-800 rounded-xl p-5">
          <p className="text-sm font-medium text-gray-300 mb-4">CPU & Memory (last 12 h)</p>
          <ResponsiveContainer width="100%" height={200}>
            <AreaChart data={metrics} margin={{ top: 0, right: 8, left: -20, bottom: 0 }}>
              <defs>
                <linearGradient id="cpu" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="5%"  stopColor="#8A4FC7" stopOpacity={0.4} />
                  <stop offset="95%" stopColor="#8A4FC7" stopOpacity={0}   />
                </linearGradient>
                <linearGradient id="mem" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="5%"  stopColor="#60a5fa" stopOpacity={0.4} />
                  <stop offset="95%" stopColor="#60a5fa" stopOpacity={0}   />
                </linearGradient>
              </defs>
              <CartesianGrid strokeDasharray="3 3" stroke="#1f2937" />
              <XAxis dataKey="time" tick={{ fill: '#6b7280', fontSize: 11 }} />
              <YAxis tick={{ fill: '#6b7280', fontSize: 11 }} unit="%" />
              <Tooltip contentStyle={{ background: '#111827', border: '1px solid #374151', borderRadius: 8 }} />
              <Legend wrapperStyle={{ fontSize: 12, color: '#9ca3af' }} />
              <Area type="monotone" dataKey="cpu"    name="CPU %"    stroke="#8A4FC7" fill="url(#cpu)" strokeWidth={2} dot={false} />
              <Area type="monotone" dataKey="memory" name="Memory %" stroke="#60a5fa" fill="url(#mem)" strokeWidth={2} dot={false} />
            </AreaChart>
          </ResponsiveContainer>
        </div>

        <div className="bg-gray-900 border border-gray-800 rounded-xl p-5">
          <p className="text-sm font-medium text-gray-300 mb-4">Requests & Errors (last 12 h)</p>
          <ResponsiveContainer width="100%" height={200}>
            <AreaChart data={metrics} margin={{ top: 0, right: 8, left: -20, bottom: 0 }}>
              <defs>
                <linearGradient id="req" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="5%"  stopColor="#34d399" stopOpacity={0.4} />
                  <stop offset="95%" stopColor="#34d399" stopOpacity={0}   />
                </linearGradient>
                <linearGradient id="err" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="5%"  stopColor="#f87171" stopOpacity={0.5} />
                  <stop offset="95%" stopColor="#f87171" stopOpacity={0}   />
                </linearGradient>
              </defs>
              <CartesianGrid strokeDasharray="3 3" stroke="#1f2937" />
              <XAxis dataKey="time" tick={{ fill: '#6b7280', fontSize: 11 }} />
              <YAxis tick={{ fill: '#6b7280', fontSize: 11 }} />
              <Tooltip contentStyle={{ background: '#111827', border: '1px solid #374151', borderRadius: 8 }} />
              <Legend wrapperStyle={{ fontSize: 12, color: '#9ca3af' }} />
              <Area type="monotone" dataKey="requests" name="Requests" stroke="#34d399" fill="url(#req)" strokeWidth={2} dot={false} />
              <Area type="monotone" dataKey="errors"   name="Errors"   stroke="#f87171" fill="url(#err)" strokeWidth={2} dot={false} />
            </AreaChart>
          </ResponsiveContainer>
        </div>
      </div>

      {/* Recent events */}
      <div className="bg-gray-900 border border-gray-800 rounded-xl">
        <div className="px-5 py-4 border-b border-gray-800">
          <p className="text-sm font-medium text-gray-300">Recent Events</p>
        </div>
        <div className="divide-y divide-gray-800">
          {events.slice(0, 5).map(ev => (
            <div key={ev.id} className="px-5 py-3 flex items-center gap-4">
              <div className="shrink-0">
                {ev.resolved
                  ? <CheckCircle size={16} className="text-emerald-500" />
                  : <AlertTriangle size={16} className="text-yellow-400" />
                }
              </div>
              <div className="flex-1 min-w-0">
                <p className="text-sm text-gray-200 truncate">{ev.message}</p>
                <p className="text-xs text-gray-500 mt-0.5">{ev.service} · {new Date(ev.timestamp).toLocaleTimeString()}</p>
              </div>
              <SeverityBadge severity={ev.severity} />
            </div>
          ))}
        </div>
      </div>
    </div>
  )
}
