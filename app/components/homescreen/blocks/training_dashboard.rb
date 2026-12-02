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

module Homescreen
  module Blocks
    class TrainingDashboard < Grids::WidgetComponent
      def render?
        TrainingDashboardQuery.allowed?(current_user)
      end

      def dashboard
        @dashboard ||= TrainingDashboardQuery.new(user: current_user, oldest_status_first:)
      end

      def oldest_status_first
        @oldest_status_first ||= [1, 2].select { |number| helpers.params["status_order_#{number}"] == "asc" }
      end

      def status_order_path(number)
        toggled = (oldest_status_first | [number]) - (oldest_status_first & [number])
        helpers.home_path(toggled.to_h { |table| ["status_order_#{table}", "asc"] })
      end

      def status_table_title(table)
        Status.where(id: table.status_ids).order(:position, :id).pluck(:name).join(", ").presence ||
          I18n.t("home_dashboard.status_table")
      end

      def status_work_packages_path(table)
        helpers.work_packages_path(query_props: dashboard.status_query_props(table.status_ids).to_json)
      end

      def deadline_label(participant)
        I18n.t("home_dashboard.days_overdue", count: (dashboard.today - participant.earliest_due_date).to_i)
      end

      def participant_work_packages_path(participant)
        helpers.work_packages_path(query_props: dashboard.participant_query_props(participant).to_json)
      end

      def overdue_work_packages_path(participant = nil)
        helpers.work_packages_path(
          query_props: dashboard.overdue_query_props(participant).to_json,
          name: :overdue
        )
      end
    end
  end
end
