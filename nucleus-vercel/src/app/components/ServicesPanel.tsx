'use client'
import clsx from 'clsx'
import { services } from '@/lib/mock-data'

const statusDot = (s: string) => clsx('w-2 h-2 rounded-full', {
  'bg-emerald-400': s === 'healthy',
  'bg-yellow-400 animate-pulse': s === 'degraded',
  'bg-red-400': s === 'down',
})

const Bar = ({ value, warn = 70, crit = 85 }: { value: number; warn?: number; crit?: number }) => {
  const color = value >= crit ? 'bg-red-400' : value >= warn ? 'bg-yellow-400' : 'bg-emerald-400'
  return (
    <div className="flex items-center gap-2">
      <div className="flex-1 bg-gray-800 rounded-full h-1.5">
        <div className={clsx('h-1.5 rounded-full transition-all', color)} style={{ width: `${value}%` }} />
      </div>
      <span className="text-xs text-gray-400 w-8 text-right">{value}%</span>
    </div>
  )
}

export default function ServicesPanel() {
  return (
    <div className="space-y-4">
      <h2 className="text-base font-semibold text-white">EKS Services</h2>
      <div className="bg-gray-900 border border-gray-800 rounded-xl overflow-hidden">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-gray-800 text-xs text-gray-500 uppercase tracking-wide">
              <th className="text-left px-5 py-3">Service</th>
              <th className="text-left px-4 py-3">Status</th>
              <th className="text-left px-4 py-3 w-40">CPU</th>
              <th className="text-left px-4 py-3 w-40">Memory</th>
              <th className="text-right px-5 py-3">Replicas</th>
              <th className="text-right px-5 py-3">Latency</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-gray-800">
            {services.map(svc => (
              <tr key={svc.name} className="hover:bg-gray-800/40 transition-colors">
                <td className="px-5 py-3 font-mono text-gray-200">{svc.name}</td>
                <td className="px-4 py-3">
                  <span className="flex items-center gap-2">
                    <span className={statusDot(svc.status)} />
                    <span className={clsx('text-xs capitalize', {
                      'text-emerald-400': svc.status === 'healthy',
                      'text-yellow-400':  svc.status === 'degraded',
                      'text-red-400':     svc.status === 'down',
                    })}>{svc.status}</span>
                  </span>
                </td>
                <td className="px-4 py-3"><Bar value={svc.cpu} /></td>
                <td className="px-4 py-3"><Bar value={svc.memory} /></td>
                <td className="px-5 py-3 text-right text-gray-400">{svc.replicas}</td>
                <td className="px-5 py-3 text-right text-gray-400">{svc.latencyMs} ms</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  )
}
