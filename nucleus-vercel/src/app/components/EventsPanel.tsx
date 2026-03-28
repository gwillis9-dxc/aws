'use client'
import { CheckCircle, AlertTriangle } from 'lucide-react'
import SeverityBadge from './SeverityBadge'
import { events } from '@/lib/mock-data'

export default function EventsPanel() {
  return (
    <div className="space-y-4">
      <h2 className="text-base font-semibold text-white">Event Log</h2>
      <div className="bg-gray-900 border border-gray-800 rounded-xl overflow-hidden">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-gray-800 text-xs text-gray-500 uppercase tracking-wide">
              <th className="text-left px-5 py-3 w-8"></th>
              <th className="text-left px-4 py-3">Time</th>
              <th className="text-left px-4 py-3">Service</th>
              <th className="text-left px-4 py-3">Message</th>
              <th className="text-left px-4 py-3">Severity</th>
              <th className="text-right px-5 py-3">Status</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-gray-800">
            {events.map(ev => (
              <tr key={ev.id} className="hover:bg-gray-800/40 transition-colors">
                <td className="px-5 py-3">
                  {ev.resolved
                    ? <CheckCircle size={15} className="text-emerald-500" />
                    : <AlertTriangle size={15} className="text-yellow-400" />
                  }
                </td>
                <td className="px-4 py-3 text-gray-500 whitespace-nowrap">
                  {new Date(ev.timestamp).toLocaleTimeString()}
                </td>
                <td className="px-4 py-3 font-mono text-xs text-gray-300">{ev.service}</td>
                <td className="px-4 py-3 text-gray-300 max-w-sm truncate">{ev.message}</td>
                <td className="px-4 py-3"><SeverityBadge severity={ev.severity} /></td>
                <td className="px-5 py-3 text-right">
                  <span className={`text-xs ${ev.resolved ? 'text-emerald-400' : 'text-yellow-400'}`}>
                    {ev.resolved ? 'Resolved' : 'Open'}
                  </span>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  )
}
