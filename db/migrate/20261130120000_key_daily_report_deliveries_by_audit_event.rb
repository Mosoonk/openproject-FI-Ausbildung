# frozen_string_literal: true

#-- copyright
# OpenProject is an open source project management software.
# Copyright (C) the OpenProject GmbH
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License version 3.
#
# See COPYRIGHT and LICENSE files for more details.
#++

class KeyDailyReportDeliveriesByAuditEvent < ActiveRecord::Migration[8.1]
  def change
    add_reference :daily_report_notification_deliveries,
                  :audit_event,
                  foreign_key: { to_table: :daily_report_audit_events },
                  index: false
    remove_index :daily_report_notification_deliveries,
                 %i[work_package_entry_id recipient_user_id event],
                 unique: true,
                 name: "index_daily_report_notification_deliveries_unique"
    add_index :daily_report_notification_deliveries,
              %i[audit_event_id recipient_user_id],
              unique: true,
              name: "index_daily_report_notification_deliveries_unique_event"

    # Deleting a user removes their notifications and then the user itself.
    remove_foreign_key :daily_report_notification_deliveries, :notifications
    add_foreign_key :daily_report_notification_deliveries, :notifications, on_delete: :nullify
    remove_foreign_key :daily_report_notification_deliveries, :users, column: :recipient_user_id
    add_foreign_key :daily_report_notification_deliveries, :users, column: :recipient_user_id, on_delete: :cascade
  end
end
