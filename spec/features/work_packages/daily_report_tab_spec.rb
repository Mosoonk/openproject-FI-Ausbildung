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

RSpec.describe "Daily Report work package tab", :js do
  let(:project) { create(:project) }
  let(:participant) { create(:user, member_with_permissions: { project => %i[view_work_packages] }) }
  let(:ausbilder) do
    create(:user,
           global_permissions: %i[manage_daily_report_entries],
           member_with_permissions: { project => %i[view_work_packages] })
  end
  let(:admin) { create(:admin) }
  let(:work_package) { create(:work_package, project:, assigned_to: participant) }
  let(:wp_page) { Pages::FullWorkPackage.new(work_package) }

  it "lets a participant create, an Ausbilder correct and an admin delete an entry" do
    # Under load the first XHR waits behind slow page assets for about ten seconds.
    using_wait_time(30) do
      login_as(participant)
      open_tab

      fill_in "Was habe ich gestern gemacht?", with: "Tests geschrieben"
      fill_in "Was werde ich heute machen?", with: "Code Review"
      fill_in "Probleme", with: "Keine"
      fill_in "Risiken", with: "Keine"
      click_button "Speichern"

      expand_entry
      expect(page).to have_text("Code Review")
      expect(page).to have_no_button("Bearbeiten")
      expect(page).to have_no_button("Löschen")

      login_as(ausbilder)
      open_tab
      expand_entry
      click_button "Bearbeiten"
      fill_in "Kommentar zur Bearbeiten", with: "Präzisiert"
      find("textarea[id^='daily-report-edit-today-']").set("Code Review mit Ausbilder")
      click_button "Änderungen speichern"

      expect(page).to have_button("Bearbeitungshistorie")
      expand_entry
      expect(page).to have_text("Code Review mit Ausbilder")

      login_as(admin)
      open_tab
      expand_entry
      fill_in "Kommentar zur Löschung", with: "Duplikat"
      click_button "Löschen"

      expect(page).to have_text("Für dieses Work Package gibt es noch keinen Daily Report.")
      expect(DailyReport::WorkPackageEntry.sole.deleted_at).to be_present
    end
  end

  def open_tab
    wp_page.visit_tab!("daily_report")
    wp_page.ensure_page_loaded
    expect(page).to have_css(".op-daily-report-tab")
  end

  def expand_entry
    find(".op-daily-report-tab--entry-toggle").click
  end
end
