'use client'
import { Shield, AlertTriangle, CheckCircle, Lock } from 'lucide-react'
import StatCard from './StatCard'
import { securitySummary } from '@/lib/mock-data'

const { securityHubFindings: f, guardDutyThreats, configCompliance, wafBlockedLast24h } = securitySummary

const FindingRow = ({ label, count, color }: { label: string; count: number; color: string }) => (
  <div className="flex items-center justify-between py-2">
    <span className="text-sm text-gray-400">{label}</span>
    <span className={`text-sm font-semibold ${color}`}>{count}</span>
  </div>
)

export default function SecurityPanel() {
  return (
    <div className="space-y-6">
      <h2 className="text-base font-semibold text-white">Security Posture</h2>

      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard label="GuardDuty Threats"   value={guardDutyThreats}              icon={Shield}        color={guardDutyThreats > 0 ? 'red' : 'green'} sub="last 24 h" />
        <StatCard label="Config Compliance"   value={`${configCompliance}%`}        icon={CheckCircle}   color="green"  sub="4 rules evaluated" />
        <StatCard label="WAF Blocked"         value={wafBlockedLast24h.toLocaleString()} icon={Lock}     color="blue"   sub="last 24 h" />
        <StatCard label="Critical Findings"   value={f.critical}                    icon={AlertTriangle} color={f.critical > 0 ? 'red' : 'green'} sub="Security Hub" />
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
        {/* Security Hub */}
        <div className="bg-gray-900 border border-gray-800 rounded-xl p-5">
          <p className="text-sm font-medium text-gray-300 mb-3">Security Hub Findings</p>
          <div className="divide-y divide-gray-800">
            <FindingRow label="Critical" count={f.critical} color="text-red-400" />
            <FindingRow label="High"     count={f.high}     color="text-orange-400" />
            <FindingRow label="Medium"   count={f.medium}   color="text-yellow-400" />
            <FindingRow label="Low"      count={f.low}      color="text-gray-400" />
          </div>
          <div className="mt-4 pt-3 border-t border-gray-800 text-xs text-gray-500">
            Standards: AWS Foundational Security Best Practices · CIS 1.2
          </div>
        </div>

        {/* Config rules */}
        <div className="bg-gray-900 border border-gray-800 rounded-xl p-5">
          <p className="text-sm font-medium text-gray-300 mb-3">AWS Config Rules</p>
          <div className="space-y-2">
            {[
              { rule: 'EKS cluster logging enabled',    pass: true  },
              { rule: 'RDS storage encrypted',          pass: true  },
              { rule: 'S3 bucket public access blocked', pass: true  },
              { rule: 'EBS volumes encrypted',          pass: true  },
            ].map(({ rule, pass }) => (
              <div key={rule} className="flex items-center gap-3 py-1.5">
                {pass
                  ? <CheckCircle size={15} className="text-emerald-400 shrink-0" />
                  : <AlertTriangle size={15} className="text-red-400 shrink-0" />
                }
                <span className="text-sm text-gray-300">{rule}</span>
                <span className={`ml-auto text-xs ${pass ? 'text-emerald-400' : 'text-red-400'}`}>
                  {pass ? 'COMPLIANT' : 'NON_COMPLIANT'}
                </span>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  )
}
