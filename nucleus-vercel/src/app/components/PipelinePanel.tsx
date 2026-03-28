'use client'
import { CheckCircle, XCircle, Clock, Loader, Circle } from 'lucide-react'
import clsx from 'clsx'
import { pipelineRuns, type PipelineStatus } from '@/lib/mock-data'

const stageIcon = (status: PipelineStatus) => {
  if (status === 'succeeded')   return <CheckCircle size={16} className="text-emerald-400" />
  if (status === 'failed')      return <XCircle     size={16} className="text-red-400" />
  if (status === 'in_progress') return <Loader      size={16} className="text-dxc-light animate-spin" />
  return                               <Circle      size={16} className="text-gray-600" />
}

const stageBg = (status: PipelineStatus) => ({
  succeeded:   'bg-emerald-400/10 border-emerald-500/30',
  failed:      'bg-red-400/10 border-red-500/30',
  in_progress: 'bg-dxc-purple/20 border-dxc-light/30',
  pending:     'bg-gray-800 border-gray-700',
}[status])

const runBadge = (run: typeof pipelineRuns[0]) => {
  const last = run.stages[run.stages.length - 1].status
  const hasFailure = run.stages.some(s => s.status === 'failed')
  if (hasFailure) return <span className="text-xs px-2 py-0.5 rounded-full bg-red-500/20 text-red-400 border border-red-500/30">Failed</span>
  if (last === 'succeeded') return <span className="text-xs px-2 py-0.5 rounded-full bg-emerald-500/20 text-emerald-400 border border-emerald-500/30">Succeeded</span>
  return <span className="text-xs px-2 py-0.5 rounded-full bg-dxc-purple/20 text-dxc-light border border-dxc-light/30">Running</span>
}

export default function PipelinePanel() {
  return (
    <div className="space-y-4">
      <h2 className="text-base font-semibold text-white">CI/CD Pipeline — nucleus-platform</h2>
      {pipelineRuns.map(run => (
        <div key={run.id} className="bg-gray-900 border border-gray-800 rounded-xl overflow-hidden">
          {/* Run header */}
          <div className="px-5 py-3 border-b border-gray-800 flex items-center justify-between gap-4">
            <div className="flex items-center gap-3">
              <span className="text-sm font-medium text-gray-200">{run.id}</span>
              <code className="text-xs bg-gray-800 px-2 py-0.5 rounded text-gray-400">{run.commit}</code>
              <span className="text-xs text-gray-500">{run.branch}</span>
            </div>
            <div className="flex items-center gap-3">
              <span className="text-xs text-gray-500">{new Date(run.startedAt).toLocaleString()}</span>
              {runBadge(run)}
            </div>
          </div>

          {/* Stages */}
          <div className="px-5 py-4 flex flex-wrap gap-3 items-center">
            {run.stages.map((stage, i) => (
              <div key={stage.name} className="flex items-center gap-2">
                <div className={clsx('flex items-center gap-2 px-3 py-1.5 rounded-lg border text-sm', stageBg(stage.status))}>
                  {stageIcon(stage.status)}
                  <span className="text-gray-200">{stage.name}</span>
                  {stage.durationS > 0 && (
                    <span className="text-xs text-gray-500 flex items-center gap-1">
                      <Clock size={11} />{stage.durationS}s
                    </span>
                  )}
                </div>
                {i < run.stages.length - 1 && (
                  <span className="text-gray-700">→</span>
                )}
              </div>
            ))}
          </div>
        </div>
      ))}
    </div>
  )
}
