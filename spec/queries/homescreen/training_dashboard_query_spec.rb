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

require "spec_helper"

RSpec.describe Homescreen::TrainingDashboardQuery do
  subject(:dashboard) { described_class.new(user:, today:) }

  shared_let(:task_type) { create(:type, name: "Aufgabe") }
  shared_let(:project_type) { create(:type, name: "Project") }
  shared_let(:other_type) { create(:type, name: "Prüfungsanmeldung AP-T1") }
  shared_let(:project) { create(:project, types: [task_type, project_type, other_type]) }
  shared_let(:user) do
    create(:user,
           global_permissions: [:manage_daily_report_entries],
           member_with_permissions: { project => [:view_work_packages] })
  end
  let(:participant_field) { create(:user_custom_field, :string, name: "Lehrjahr", admin_only: false) }
  let(:today) { Date.current }

  current_user { user }

  before { Setting.training_dashboard_task_type_ids = [task_type.id.to_s, project_type.id.to_s] }

  describe "status tables" do
    shared_let(:first_status) { create(:status, name: "First") }
    shared_let(:second_status) { create(:closed_status, name: "Second") }

    before do
      Setting.training_dashboard_first_table_status_ids = [first_status.id.to_s]
      Setting.training_dashboard_second_table_status_ids = [second_status.id.to_s]
    end

    it "lists only visible selected-type work packages of each table's statuses" do
      first = create_task(status: first_status)
      second = create_task(status: second_status, type: project_type)
      create_task(status: first_status, type: other_type)
      create_task(status: create(:status))
      create_task(status: first_status, project: create(:project, public: false))
      archived = create(:project, public: true)
      create_task(status: first_status, project: archived)
      archived.update_column(:active, false)

      expect(dashboard.status_tables.map(&:work_packages)).to eq([[first], [second]])
      expect(dashboard.status_tables.map(&:count)).to eq([1, 1])
    end

    it "orders by when the current status was set, ignoring later changes and earlier stays in it" do
      older = create_task(status: first_status, journals: {
                            5.days.ago => { status_id: first_status.id },
                            1.day.ago => { status_id: first_status.id, subject: "Changed later" }
                          })
      returned = create_task(status: first_status, journals: {
                               9.days.ago => { status_id: first_status.id },
                               8.days.ago => { status_id: second_status.id },
                               2.days.ago => { status_id: first_status.id }
                             })

      expect(dashboard.status_tables.first.work_packages).to eq([returned, older])
      reversed = described_class.new(user:, oldest_status_first: [1])
      expect(reversed.status_tables.first.work_packages).to eq([older, returned])
    end

    it "caps the rows but counts everything" do
      stub_const("#{described_class}::STATUS_TABLE_LIMIT", 1)
      2.times { create_task(status: first_status) }

      expect(dashboard.status_tables.first).to have_attributes(count: 2, work_packages: have_attributes(size: 1))
    end

    it "shows nothing when no status is selected" do
      Setting.training_dashboard_first_table_status_ids = []
      create_task(status: first_status)

      expect(dashboard.status_tables.first).to have_attributes(count: 0, work_packages: [], status_ids: [])
    end
  end

  describe "participants without open tasks" do
    it "lists each participant with no tasks, only closed tasks or only unselected types once" do
      unassigned = create_participant
      finished = create_participant
      other = create_participant
      2.times { create_task(assigned_to: finished, status: create(:closed_status)) }
      2.times { create_task(assigned_to: other, type: other_type) }

      expect(dashboard.participants_without_tasks).to contain_exactly(unassigned, finished, other)
    end

    it "does not list a participant who also has one open selected task" do
      participant = create_participant
      create_task(assigned_to: participant, status: create(:closed_status, name: "Open but closed"))
      create_task(assigned_to: participant, type: other_type)
      create_task(assigned_to: participant, status: create(:status, name: "Done but open", category: nil))

      expect(dashboard.participants_without_tasks).to be_empty
    end

    it "counts selected Project parents and changes availability when Project is deselected" do
      participant = create_participant
      parent = create_task(assigned_to: participant, type: project_type)
      create_task(parent:)

      expect(dashboard.participants_without_tasks).to be_empty

      Setting.training_dashboard_task_type_ids = [task_type.id.to_s]
      expect(described_class.new(user:).participants_without_tasks).to eq([participant])
    end

    it "only counts direct assignments, consistently with the native assignee filter" do
      participant = create_participant
      create_task(assigned_to: create(:group, members: [participant]))

      expect(dashboard.participants_without_tasks).to eq([participant])
    end

    it "does not infer assignments from hidden work packages" do
      participant = create_participant
      create_task(project: create(:project, public: false), assigned_to: participant)

      expect(dashboard.participants_without_tasks).to eq([participant])
    end

    it "excludes users without Lehrjahr, locked users, administrators and invisible users" do
      participant = create_participant
      create_participant(admin: true)
      create_participant(status: User.statuses[:locked])
      create_participant(member_with_permissions: {})
      create(:user, member_with_permissions: { project => [:view_work_packages] })

      expect(dashboard.participants_without_tasks).to eq([participant])
    end
  end

  describe "deadlines" do
    it "lists participants once, ordered by their oldest open selected deadline" do
      oldest = create_participant
      recent = create_participant
      create_task(assigned_to: recent, due_date: today - 2)
      create_task(assigned_to: oldest, type: project_type, due_date: today - 17)
      create_task(assigned_to: oldest, due_date: today - 3)
      create_task(assigned_to: oldest, due_date: today - 40, status: create(:closed_status))
      create_task(assigned_to: recent, type: other_type, due_date: today - 50)

      expect(dashboard.deadlines.map(&:id)).to eq([oldest.id, recent.id])
      expect(dashboard.deadlines.map(&:earliest_due_date)).to eq([today - 17, today - 2])
      expect(dashboard.overdue_items_count).to eq(3)
    end

    it "ignores today, future dates, missing dates, closed tasks and unselected types" do
      participant = create_participant
      [today, today + 1, nil].each { |due_date| create_task(assigned_to: participant, due_date:) }
      create_task(assigned_to: participant, due_date: today - 1, status: create(:closed_status))
      create_task(assigned_to: participant, due_date: today - 1, type: other_type)

      expect(dashboard.deadlines).to be_empty
      expect(dashboard.overdue_items_count).to be_zero
    end

    it "does not disclose hidden dates or invisible participants" do
      participant = create_participant
      invisible_participant = create_participant(member_with_permissions: {})
      create_task(assigned_to: participant, due_date: today - 2)
      create_task(project: create(:project, public: false), assigned_to: participant, due_date: today - 100)
      create_task(assigned_to: invisible_participant, due_date: today - 30)

      expect(dashboard.deadlines.map(&:id)).to eq([participant.id])
      expect(dashboard.deadlines.first.earliest_due_date).to eq(today - 2)
    end

    it "uses a bounded query count to load names and dates for many participants" do
      10.times { create_task(assigned_to: create_participant, due_date: today - 1) }
      dashboard.participant_field_available?
      dashboard.overdue_items_count

      expect do
        dashboard.deadlines.each { |participant| [participant.name, participant.earliest_due_date] }
      end.to have_a_query_limit(3)
      expect(dashboard.deadlines.size).to eq(10)
    end
  end

  describe "native work package navigation" do
    it "links to overdue tasks using internal type and assignee IDs" do
      participant = create_participant
      filters = dashboard.overdue_query_props(participant).fetch(:f)

      expect(filters).to contain_exactly(
        { "n" => "dueDate", "o" => "<t-", "v" => ["1"] },
        { "n" => "status", "o" => "o", "v" => [] },
        { "n" => "type", "o" => "=", "v" => [task_type.id.to_s, project_type.id.to_s] },
        { "n" => "assignee", "o" => "=", "v" => [participant.id.to_s] }
      )
    end

    it "links to the full participant history using only the assignee filter" do
      participant = create_participant

      expect(dashboard.participant_query_props(participant).fetch(:f)).to eq(
        [{ "n" => "assignee", "o" => "=", "v" => [participant.id.to_s] }]
      )
    end
  end

  describe "authorization and missing participant fields" do
    it "allows administrators" do
      admin = create(:admin)
      create_task

      expect(described_class.allowed?(admin)).to be true
      Setting.training_dashboard_first_table_status_ids = [WorkPackage.last.status_id.to_s]
      expect(described_class.new(user: admin).status_tables.first.count).to eq(1)
    end

    it "returns no data to ordinary participants" do
      participant = create_participant
      create_task(assigned_to: participant, due_date: today - 1)
      restricted = described_class.new(user: participant)

      expect(described_class.allowed?(participant)).to be false
      Setting.training_dashboard_first_table_status_ids = [WorkPackage.last.status_id.to_s]
      expect(restricted.status_tables.first.count).to eq(0)
      expect(restricted.deadlines).to be_empty
      expect(restricted.participants_without_tasks).to be_empty
    end

    it "rejects anonymous and locked viewers" do
      expect(described_class.allowed?(User.anonymous)).to be false
      user.update!(status: User.statuses[:locked])
      expect(described_class.allowed?(user)).to be false
    end

    it "does not expose an admin-only Lehrjahr field" do
      create_task(assigned_to: create_participant, due_date: today - 1)
      participant_field.update!(admin_only: true)

      expect(dashboard).not_to be_participant_field_available
      expect(dashboard.participants_without_tasks).to be_empty
      expect(dashboard.deadlines).to be_empty
    end

    it "handles installations without Lehrjahr" do
      expect(dashboard).not_to be_participant_field_available
      expect(dashboard.participants_without_tasks).to be_empty
      expect(dashboard.deadlines).to be_empty
    end
  end

  def create_task(**attributes)
    create(:work_package, project:, type: task_type, **attributes)
  end

  def create_participant(**attributes)
    create(:user,
           custom_field_values: { participant_field.id => "LJ_1" },
           member_with_permissions: { project => [:view_work_packages] },
           **attributes)
  end
end
