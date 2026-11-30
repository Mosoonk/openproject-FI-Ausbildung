# frozen_string_literal: true

module DailyReport
  class NotifyWatchersJob < ApplicationJob
    queue_with_priority :notification

    def perform(audit_event_id)
      NotifyWatchersService.new.call(audit_event: AuditEvent.find(audit_event_id))
    end
  end
end
