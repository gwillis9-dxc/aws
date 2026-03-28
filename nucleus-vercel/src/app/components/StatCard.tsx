import clsx from 'clsx'
import type { LucideIcon } from 'lucide-react'

interface Props {
  label: string
  value: string | number
  sub?: string
  icon: LucideIcon
  color?: 'green' | 'yellow' | 'red' | 'purple' | 'blue'
}

const colorMap = {
  green:  'text-emerald-400 bg-emerald-400/10',
  yellow: 'text-yellow-400 bg-yellow-400/10',
  red:    'text-red-400 bg-red-400/10',
  purple: 'text-dxc-light bg-dxc-purple/20',
  blue:   'text-blue-400 bg-blue-400/10',
}

export default function StatCard({ label, value, sub, icon: Icon, color = 'purple' }: Props) {
  return (
    <div className="bg-gray-900 border border-gray-800 rounded-xl p-5">
      <div className="flex items-start justify-between">
        <div>
          <p className="text-xs text-gray-500 uppercase tracking-wide">{label}</p>
          <p className="text-2xl font-bold text-white mt-1">{value}</p>
          {sub && <p className="text-xs text-gray-500 mt-1">{sub}</p>}
        </div>
        <div className={clsx('p-2 rounded-lg', colorMap[color])}>
          <Icon size={18} />
        </div>
      </div>
    </div>
  )
}
