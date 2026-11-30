# frozen_string_literal: true

module DailyReport
  class NotifyWatchersService
    def call(audit_event:)
      recipients(audit_event.work_package_entry).where.not(id: audit_event.actor_user_id).find_each do |recipient|
        notify(recipient:, audit_event:)
      end
    end

    private

    def recipients(entry)
      watcher_ids = User.watcher_recipients(entry.work_package).select(:id)
      daily_report_ids = daily_report_recipients(entry.work_package).select(:id)

      User
        .where(id: watcher_ids)
        .or(User.where(id: daily_report_ids))
        .distinct
    end

    def daily_report_recipients(work_package)
      User
        .allowed(:view_work_packages, work_package.project)
        .where(
          id: NotificationSetting
                .applicable(work_package.project)
                .where(daily_report: true)
                .select(:user_id)
        )
    end

    def notify(recipient:, audit_event:) # rubocop:disable Metrics/AbcSize
      ApplicationRecord.transaction do
        delivery = NotificationDelivery.create_or_find_by!(audit_event:, recipient:) do |new_delivery|
          new_delivery.work_package_entry = audit_event.work_package_entry
          new_delivery.event = audit_event.event
        end

        delivery.with_lock do
          next if delivery.notification_id.present?

          result = Notifications::CreateService.new(user: audit_event.actor).call(
            recipient:,
            actor: audit_event.actor,
            resource: audit_event.work_package,
            reason: :daily_report
          )
          raise ActiveRecord::RecordInvalid, result.result unless result.success?

          delivery.update!(notification: result.result)
        end
      end
    end
  end
end
