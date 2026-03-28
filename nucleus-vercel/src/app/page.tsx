'use client'
import { useState } from 'react'
import Sidebar from './components/Sidebar'
import OverviewPanel from './components/OverviewPanel'
import PipelinePanel from './components/PipelinePanel'
import SecurityPanel from './components/SecurityPanel'
import ServicesPanel from './components/ServicesPanel'
import EventsPanel from './components/EventsPanel'

type View = 'overview' | 'pipeline' | 'security' | 'services' | 'events' | 'settings'

export default function Home() {
  const [view, setView] = useState<View>('overview')

  const titles: Record<View, string> = {
    overview: 'Operations Overview',
    pipeline: 'CI/CD Pipeline',
    security: 'Security',
    services: 'Services',
    events:   'Event Log',
    settings: 'Settings',
  }

  return (
    <div className="flex h-screen overflow-hidden">
      <Sidebar active={view} onNavigate={(id) => setView(id as View)} />

      <div className="flex-1 flex flex-col overflow-hidden">
        {/* Top bar */}
        <header className="shrink-0 h-14 bg-gray-900 border-b border-gray-800 flex items-center justify-between px-6">
          <h1 className="text-sm font-semibold text-gray-100">{titles[view]}</h1>
          <div className="flex items-center gap-4">
            <span className="flex items-center gap-1.5 text-xs text-emerald-400">
              <span className="w-1.5 h-1.5 rounded-full bg-emerald-400 animate-pulse" />
              Live
            </span>
            <span className="text-xs text-gray-500 bg-gray-800 px-2 py-1 rounded">
              nucleus-demo · eu-west-1
            </span>
          </div>
        </header>

        {/* Content */}
        <main className="flex-1 overflow-y-auto p-6">
          {view === 'overview'  && <OverviewPanel />}
          {view === 'pipeline'  && <PipelinePanel />}
          {view === 'security'  && <SecurityPanel />}
          {view === 'services'  && <ServicesPanel />}
          {view === 'events'    && <EventsPanel />}
          {view === 'settings'  && (
            <div className="text-gray-500 text-sm">Settings — coming soon.</div>
          )}
        </main>
      </div>
    </div>
  )
}
