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

RSpec.describe "Home block and font preferences", :skip_csrf, type: :rails_request do
  let(:user) { create(:user, preferences: { theme: "light" }) }

  before { login_as(user) }

  def save(pref) = patch("/my/settings", params: { pref: })

  it "hides and restores home page blocks" do
    get home_path
    expect(page).to have_css("h3", text: "News")

    save(hidden_home_blocks: ["", "news"])
    get home_path
    expect(page).to have_no_css("h3", text: "News")

    get "/my/interface"
    expect(page).to have_checked_field("News")
    expect(page).to have_unchecked_field("My meetings")

    save(hidden_home_blocks: [""])
    expect(user.pref.reload.hidden_home_blocks).to be_empty
  end

  it "applies and resets the selected fonts" do
    save(interface_font: "georgia", work_package_description_font: "courier")
    get "/my/interface"

    expect(page).to have_css("html[style*='--body-font-family: Georgia']")
    expect(page).to have_css("html[style*='--wp-description-font-family: \"Courier New\"']")

    save(interface_font: "", work_package_description_font: "")
    get "/my/interface"
    expect(page).to have_no_css("html[style*='font-family']")
  end

  it "rejects unknown fonts and blocks" do
    save(interface_font: "x; background: red")
    save(hidden_home_blocks: ["training_dashboard"])

    expect(user.pref.reload).to have_attributes(interface_font: nil, hidden_home_blocks: [])
  end
end
