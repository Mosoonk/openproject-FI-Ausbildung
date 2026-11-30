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

RSpec.describe DailyReport::WorkPackageEntry, "when referenced records are deleted" do
  shared_let(:admin) { create(:admin) }
  let(:author) { create(:user) }
  let(:project) { create(:project) }
  let(:work_package) { create(:work_package, project:, assigned_to: author) }
  let!(:entry) do
    described_class.create!(
      work_package:, author:, updated_by: author, entry_date: Date.current,
      yesterday_text: "yesterday", today_text: "today", issue_text: "problem", risks_text: "risk"
    )
  end
  let!(:audit_event) { entry.audit_events.create!(work_package:, author:, actor: author, event: "created") }

  it "refuses to delete the work package and keeps the entry" do
    result = WorkPackages::DeleteService.new(user: admin, model: work_package).call

    expect(result).to be_failure
    expect(WorkPackage.exists?(work_package.id)).to be true
    expect(entry.reload).to be_present
  end

  it "refuses to delete the project" do
    contract = Projects::DeleteContract.new(project, admin)

    expect(contract.validate).to be false
    expect(contract.errors.symbols_for(:base)).to include(:daily_report_entries_present)
  end

  it "deletes the author and hands the history over to the deleted user" do
    watcher = create(:user, member_with_permissions: { project => %i[view_work_packages] })
    create(:watcher, watchable: work_package, user: watcher)
    create(:notification_setting, user: watcher, project:, watched: true)
    DailyReport::NotifyWatchersService.new.call(audit_event:)
    deliveries = DailyReport::NotificationDelivery.where(recipient_user_id: watcher.id)
    expect(deliveries.pluck(:notification_id)).to contain_exactly(be_present)

    Principals::DeleteJob.perform_now(author.reload)
    Principals::DeleteJob.perform_now(watcher.reload)

    expect(User.exists?(author.id)).to be false
    expect(User.exists?(watcher.id)).to be false
    expect(entry.reload.author).to eq(DeletedUser.first)
    expect(audit_event.reload.actor).to eq(DeletedUser.first)
    expect(deliveries).to be_empty
  end
end
