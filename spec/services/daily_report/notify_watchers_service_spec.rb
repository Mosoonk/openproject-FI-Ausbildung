# frozen_string_literal: true

require "spec_helper"

RSpec.describe DailyReport::NotifyWatchersService, type: :model do
  let(:project) { create(:project) }
  let(:actor) { create(:user, member_with_permissions: { project => %i[view_work_packages] }) }
  let(:watcher_user) { create(:user, member_with_permissions: { project => %i[view_work_packages] }) }
  let(:work_package) { create(:work_package, project:, assigned_to: actor) }
  let(:entry) do
    DailyReport::WorkPackageEntry.create!(
      author: actor,
      work_package:,
      updated_by: actor,
      entry_date: Date.current,
      yesterday_text: "yesterday",
      today_text: "today",
      issue_text: "problem",
      risks_text: "risk"
    )
  end

  before do
    create(:watcher, watchable: work_package, user: watcher_user)
    create(:notification_setting, user: watcher_user, project:, watched: true)
  end

  def audit_event(event)
    entry.audit_events.create!(work_package:, author: actor, actor:, event:)
  end

  def set_daily_report_preference(user, value, project: nil)
    NotificationSetting.find_or_initialize_by(user:, project:).update!(daily_report: value)
  end

  it "creates one in-app notification for an eligible watcher and is idempotent" do
    service = described_class.new

    expect do
      created = audit_event("created")
      service.call(audit_event: created)
      service.call(audit_event: created)
    end.to change(Notification, :count).by(1)
      .and change(DailyReport::NotificationDelivery, :count).by(1)

    notification = Notification.last
    expect(notification).to have_attributes(recipient: watcher_user, actor:, resource: work_package, reason: "daily_report")
    expect(notification.journal_id).to be_nil
  end

  it "notifies again for every later correction of the same entry" do
    service = described_class.new

    expect do
      service.call(audit_event: audit_event("corrected"))
      service.call(audit_event: audit_event("corrected"))
    end.to change(Notification.where(recipient: watcher_user), :count).by(2)
  end

  it "excludes the actor even when the actor watches the Work Package" do
    create(:watcher, watchable: work_package, user: actor)
    create(:notification_setting, user: actor, project:, watched: true)

    described_class.new.call(audit_event: audit_event("created"))

    expect(Notification.where(recipient: actor)).to be_empty
  end

  it "does not notify a watcher whose watched preference is disabled" do
    NotificationSetting.where(user: watcher_user, project:).update_all(watched: false)

    expect do
      described_class.new.call(audit_event: audit_event("created"))
    end.not_to change(Notification, :count)
  end

  it "notifies a user who enabled Daily Reports for all projects" do
    subscriber = create(:user, member_with_permissions: { project => %i[view_work_packages] })
    set_daily_report_preference(subscriber, true)

    described_class.new.call(audit_event: audit_event("created"))

    expect(Notification.where(recipient: subscriber)).to contain_exactly(
      have_attributes(actor:, resource: work_package, reason: "daily_report")
    )
  end

  it "combines watcher and Daily Report subscribers" do
    subscriber = create(:user, member_with_permissions: { project => %i[view_work_packages] })
    set_daily_report_preference(subscriber, true)

    described_class.new.call(audit_event: audit_event("created"))

    expect(Notification.where(resource: work_package).pluck(:recipient_id))
      .to contain_exactly(watcher_user.id, subscriber.id)
  end

  it "respects a project-specific opt-out for Daily Reports" do
    subscriber = create(:user, member_with_permissions: { project => %i[view_work_packages] })
    set_daily_report_preference(subscriber, true)
    set_daily_report_preference(subscriber, false, project:)

    described_class.new.call(audit_event: audit_event("created"))

    expect(Notification.where(recipient: subscriber)).to be_empty
  end

  it "does not notify a globally subscribed user who cannot view the Work Package" do
    subscriber = create(:user)
    set_daily_report_preference(subscriber, true)

    described_class.new.call(audit_event: audit_event("created"))

    expect(Notification.where(recipient: subscriber)).to be_empty
  end
end
