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

class My::HomeBlocksForm < ApplicationForm
  form do |f|
    f.fieldset_group(title: attribute_name(:header_home_blocks), mt: 3) do |fg|
      fg.check_box_group(name: :hidden_home_blocks, label: attribute_name(:hidden_home_blocks)) do |group|
        UserPreference::HIDEABLE_HOME_BLOCKS.each do |block|
          group.check_box(label: helpers.t("home_dashboard.blocks.#{block}"), value: block)
        end
      end

      fg.submit(name: :submit, label: attribute_name(:button_update_home_blocks), scheme: :default)
    end
  end
end
