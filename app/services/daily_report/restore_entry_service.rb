# frozen_string_literal: true

module DailyReport
  class RestoreEntryService
    def initialize(user:)
      @user = user
    end

    def call(entry:, lock_version:) # rubocop:disable Metrics/AbcSize
      return ServiceResult.failure(errors: { base: :error_unauthorized }) unless policy(entry).delete?

      ApplicationRecord.transaction do
        entry.update!(lock_version:, deleted_at: nil, deleted_by: nil)
        entry.audit_events.create!(work_package: entry.work_package, author: entry.author, actor: user, event: "restored")
      end
      ServiceResult.success(result: entry)
    rescue ActiveRecord::StaleObjectError
      entry.errors.add(:lock_version, :stale)
      ServiceResult.failure(result: entry, errors: entry.errors)
    rescue ActiveRecord::RecordInvalid => e
      ServiceResult.failure(result: e.record, errors: e.record.errors)
    end

    private

    attr_reader :user

    def policy(entry)
      EntryPolicy.new(user:, work_package: entry.work_package)
    end
  end
end
