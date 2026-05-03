// Wrapper for any update/insert/delete that should be auditable.
// Every domain mutation in server actions goes through this so we get a uniform audit trail.

import type { SupabaseClient } from "@supabase/supabase-js";

type AuditAction = "create" | "update" | "delete";

export async function recordAudit(
  supabase: SupabaseClient,
  args: {
    orgId: string;
    userId: string;
    entityType: string;
    entityId: string;
    action: AuditAction;
    changedFields?: Record<string, { old: unknown; new: unknown }>;
  },
) {
  const { error } = await supabase.from("audit_log").insert({
    org_id: args.orgId,
    user_id: args.userId,
    entity_type: args.entityType,
    entity_id: args.entityId,
    action: args.action,
    changed_fields: args.changedFields ?? null,
  });

  if (error) {
    // Audit must not silently fail; surface it.
    throw new Error(`Audit log write failed: ${error.message}`);
  }
}

// Diff two objects, returning {field: {old, new}} for fields whose values changed.
// Use before issuing an update so audit captures only real changes.
export function diff<T extends Record<string, unknown>>(
  before: T,
  after: Partial<T>,
): Record<string, { old: unknown; new: unknown }> {
  const changes: Record<string, { old: unknown; new: unknown }> = {};
  for (const key of Object.keys(after)) {
    if (before[key] !== after[key]) {
      changes[key] = { old: before[key], new: after[key] };
    }
  }
  return changes;
}
