'use client'
import { useState } from 'react'
import { Activity, GitBranch, Shield, Cpu, Bell, Settings, ChevronRight } from 'lucide-react'
import clsx from 'clsx'

const nav = [
  { id: 'overview',  label: 'Overview',       icon: Activity    },
  { id: 'pipeline',  label: 'CI/CD Pipeline', icon: GitBranch   },
  { id: 'security',  label: 'Security',       icon: Shield      },
  { id: 'services',  label: 'Services',       icon: Cpu         },
  { id: 'events',    label: 'Event Log',      icon: Bell        },
  { id: 'settings',  label: 'Settings',       icon: Settings    },
]

interface Props {
  active: string
  onNavigate: (id: string) => void
}

export default function Sidebar({ active, onNavigate }: Props) {
  return (
    <aside className="w-60 shrink-0 bg-gray-900 border-r border-gray-800 flex flex-col">
      {/* Logo */}
      <div className="px-5 py-5 border-b border-gray-800">
        <div className="flex items-center gap-2">
          <div className="w-7 h-7 rounded bg-dxc-purple flex items-center justify-center text-xs font-bold text-white">N</div>
          <div>
            <p className="text-sm font-semibold text-white leading-none">DXC Nucleus</p>
            <p className="text-xs text-gray-500 mt-0.5">Demo Environment</p>
          </div>
        </div>
      </div>

      {/* Nav */}
      <nav className="flex-1 px-3 py-4 space-y-0.5">
        {nav.map(({ id, label, icon: Icon }) => (
          <button
            key={id}
            onClick={() => onNavigate(id)}
            className={clsx(
              'w-full flex items-center gap-3 px-3 py-2 rounded-lg text-sm transition-colors',
              active === id
                ? 'bg-dxc-purple text-white'
                : 'text-gray-400 hover:bg-gray-800 hover:text-gray-100'
            )}
          >
            <Icon size={16} />
            {label}
            {active === id && <ChevronRight size={14} className="ml-auto" />}
          </button>
        ))}
      </nav>

      {/* Footer */}
      <div className="px-5 py-4 border-t border-gray-800 text-xs text-gray-600">
        AWS eu-west-1 · EKS 1.29
      </div>
    </aside>
  )
}
