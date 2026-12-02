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
  class TrainingDashboardQuery
    STATUS_SETTINGS = %i[
      training_dashboard_first_table_status_ids
      training_dashboard_second_table_status_ids
    ].freeze
    STATUS_TABLE_LIMIT = 20
    # shortcut: a status change merged into an aggregated journal gets that journal's start time,
    # record status changes separately if minute precision matters
    STATUS_SINCE_JOIN = <<~SQL.squish.freeze
      LEFT JOIN LATERAL (
        SELECT MIN(journals.created_at) AS since
        FROM journals
        WHERE journals.journable_type = 'WorkPackage'
          AND journals.journable_id = work_packages.id
          AND journals.version > COALESCE((
            SELECT MAX(previous.version)
            FROM journals previous
            INNER JOIN work_package_journals data ON data.id = previous.data_id
            WHERE previous.journable_type = 'WorkPackage'
              AND previous.data_type = 'Journal::WorkPackageJournal'
              AND previous.journable_id = work_packages.id
              AND data.status_id != work_packages.status_id
          ), 0)
      ) current_status ON TRUE
    SQL
    StatusTable = Data.define(:status_ids, :count, :work_packages)

    attr_reader :today

    def self.allowed?(user)
      user.active? && (user.admin? || user.allowed_globally?(:manage_daily_report_entries))
    end

    def self.available_types
      Type.order(:position, :id)
    end

    def self.available_statuses
      Status.order(:position, :id)
    end

    def initialize(user:, today: Date.current, oldest_status_first: [])
      @user = user
      @today = today
      @oldest_status_first = oldest_status_first
    end

    def status_tables
      @status_tables ||= STATUS_SETTINGS.map.with_index(1) do |setting, number|
        status_ids = Status.where(id: Setting[setting]).pluck(:id).map(&:to_s)
        scope = tasks.where(status_id: status_ids)

        StatusTable.new(
          status_ids:,
          count: scope.count,
          work_packages: ordered_by_status_date(scope, number)
        )
      end
    end

    def status_query_props(status_ids)
      { c: %w[id project type subject status assignee dueDate],
        t: "updatedAt:desc",
        f: [{ "n" => "type", "o" => "=", "v" => task_type_ids },
            { "n" => "status", "o" => "=", "v" => status_ids }] }
    end

    def deadlines
      return @deadlines if defined?(@deadlines)

      earliest_dates = overdue_tasks
        .group(:assigned_to_id)
        .select("assigned_to_id, MIN(due_date) AS earliest_due_date")

      @deadlines = participants
        .joins("INNER JOIN (#{earliest_dates.to_sql}) overdue ON overdue.assigned_to_id = users.id")
        .select("users.*, overdue.earliest_due_date")
        .order("overdue.earliest_due_date ASC", :id)
        .to_a
    end

    def participants_without_tasks
      return @participants_without_tasks if defined?(@participants_without_tasks)

      assigned_ids = open_tasks.where.not(assigned_to_id: nil).select(:assigned_to_id)

      @participants_without_tasks = participants
        .where.not(id: assigned_ids)
        .ordered_by_name
        .to_a
    end

    def participant_field_available?
      participant_field.present?
    end

    def participant_query_props(participant)
      { c: %w[id project type subject status assignee dueDate],
        f: [{ "n" => "assignee", "o" => "=", "v" => [participant.id.to_s] }] }
    end

    def overdue_query_props(participant = nil)
      WorkPackages::DefaultQueryGeneratorService.overdue_query.deep_merge(
        c: %w[id project type subject status assignee dueDate],
        t: "dueDate:asc,id:asc",
        f: [{ "n" => "type", "o" => "=", "v" => task_type_ids }] +
          (participant ? participant_query_props(participant).fetch(:f) : [])
      ) do |key, existing, replacement|
        key == :f ? existing + replacement : replacement
      end
    end

    def overdue_items_count
      @overdue_items_count ||= overdue_tasks.count
    end

    private

    attr_reader :user, :oldest_status_first

    def ordered_by_status_date(scope, number)
      scope.preload(:status, :assigned_to).joins(STATUS_SINCE_JOIN)
        .order(status_since_order(number), id: :desc).limit(STATUS_TABLE_LIMIT).to_a
    end

    def status_since_order(number)
      status_since = Arel.sql("COALESCE(current_status.since, work_packages.created_at)")
      oldest_status_first.include?(number) ? status_since.asc : status_since.desc
    end

    def visible_work_packages
      return WorkPackage.none unless self.class.allowed?(user)

      WorkPackage.visible(user).joins(:project).where(projects: { active: true })
    end

    def tasks
      visible_work_packages
        .joins(:status)
        .where(type_id: task_type_ids)
    end

    def open_tasks
      tasks.with_status_open
    end

    def overdue_tasks
      open_tasks.where(due_date: ...today)
    end

    def task_type_ids
      @task_type_ids ||= Type.where(id: Setting.training_dashboard_task_type_ids).pluck(:id).map(&:to_s)
    end

    def participant_field
      return unless self.class.allowed?(user)
      return @participant_field if defined?(@participant_field)

      @participant_field = UserCustomField.visible(user).find_by(name: "Lehrjahr")
    end

    def participants
      return User.none unless participant_field

      participant_ids = CustomValue
        .where(customized_type: "Principal", custom_field: participant_field)
        .where.not(value: [nil, ""])
        .select(:customized_id)

      User.visible(user).active.where(admin: false, id: participant_ids)
    end
  end
end
